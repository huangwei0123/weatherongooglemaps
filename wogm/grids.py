"""Grid samplers: evaluate a gridded field at arbitrary lon/lat points (tile pixel centres).

Two kinds of grid are supported, chosen from the DataArray:

* **lat/lon** (GFS 0.25°): dims ``latitude``/``longitude``; :func:`sample_latlon`.
* **projected** (NOAA DAFS 3 km): dims ``(y, x)`` with ``attrs["wogm_grid"] == "projected"``
  and the GRIB grid keys as ``GRIB_<key>`` attrs (see ``wogm.dafs.open_field``).
  Lambert conformal (CONUS) and north polar stereographic (Alaska) grids are
  handled with pyproj on a sphere (``shapeOfTheEarth = 6``, R = 6371229 m).

Both return NaN outside the grid, which the renderer draws transparent.
"""

from __future__ import annotations

import threading
from collections.abc import Mapping
from dataclasses import dataclass
from typing import Any

import numpy as np
import xarray as xr
from pyproj import Proj

MAX_MERC_LAT = 85.05112877980659  # latitude where Web Mercator y = ±pi
DEFAULT_EARTH_RADIUS = 6371229.0


def _coord(da: xr.DataArray, *names: str) -> str:
    for name in names:
        if name in da.dims:
            return name
    raise ValueError(f"DataArray has none of the dims {names}: {da.dims}")


def bilinear(vals: np.ndarray, fi: np.ndarray, fj: np.ndarray) -> np.ndarray:
    """Bilinear interpolation of ``vals[j, i]`` at fractional indices; NaN outside ``[0, N-1]``."""
    ny, nx = vals.shape
    fi = np.asarray(fi, dtype=float)
    fj = np.asarray(fj, dtype=float)
    eps = 1e-9
    outside = ~((fi >= -eps) & (fi <= nx - 1 + eps) & (fj >= -eps) & (fj <= ny - 1 + eps))
    fi_c = np.where(outside, 0.0, fi)
    fj_c = np.where(outside, 0.0, fj)
    i0 = np.clip(np.floor(fi_c).astype(int), 0, nx - 2)
    j0 = np.clip(np.floor(fj_c).astype(int), 0, ny - 2)
    wx = np.clip(fi_c - i0, 0.0, 1.0)
    wy = np.clip(fj_c - j0, 0.0, 1.0)
    v00 = vals[j0, i0]
    v01 = vals[j0, i0 + 1]
    v10 = vals[j0 + 1, i0]
    v11 = vals[j0 + 1, i0 + 1]
    out = (1 - wy) * ((1 - wx) * v00 + wx * v01) + wy * ((1 - wx) * v10 + wx * v11)
    out = np.asarray(out, dtype=float)
    out[outside] = np.nan
    return out


def nearest(vals: np.ndarray, fi: np.ndarray, fj: np.ndarray) -> np.ndarray:
    """Nearest-neighbour lookup (for categorical fields); NaN outside the grid."""
    ny, nx = vals.shape
    i = np.rint(np.asarray(fi, dtype=float))
    j = np.rint(np.asarray(fj, dtype=float))
    outside = ~((i >= 0) & (i <= nx - 1) & (j >= 0) & (j <= ny - 1))
    i = np.where(outside, 0, i).astype(int)
    j = np.where(outside, 0, j).astype(int)
    out = np.asarray(vals[j, i], dtype=float)
    out[outside] = np.nan
    return out


def sample_latlon(da: xr.DataArray, lon: np.ndarray, lat: np.ndarray, method: str = "bilinear") -> np.ndarray:
    """Sample a regular lat/lon grid at the given points.

    Handles 0..360 or -180..180 source longitudes (periodic wrap for global
    grids), north-to-south or south-to-north latitude order, and clips query
    latitudes to the Web Mercator limit. Points outside a regional grid are NaN.
    """
    lat_name = _coord(da, "latitude", "lat")
    lon_name = _coord(da, "longitude", "lon")
    da = da.transpose(lat_name, lon_name)
    lats = np.asarray(da[lat_name].values, dtype=float)
    lons = np.asarray(da[lon_name].values, dtype=float)
    vals = np.asarray(da.values, dtype=float)
    if lats.size < 2 or lons.size < 2:
        raise ValueError("grid needs at least 2 points in each dimension")
    if lats[0] > lats[-1]:
        lats = lats[::-1]
        vals = vals[::-1, :]

    dlon = (lons[-1] - lons[0]) / (lons.size - 1)
    dlat = (lats[-1] - lats[0]) / (lats.size - 1)
    is_global = abs(lons[-1] + dlon - lons[0] - 360.0) < 1e-6 * max(1.0, abs(dlon))
    if is_global:
        vals = np.concatenate([vals, vals[:, :1]], axis=1)
        lonq = np.mod(np.asarray(lon, dtype=float) - lons[0], 360.0) + lons[0]
    else:
        lonq = np.asarray(lon, dtype=float)
        # bring query longitudes into the grid's convention
        lonq = np.where(lonq < lons[0], lonq + 360.0, lonq)
        lonq = np.where(lonq > lons[-1], lonq - 360.0, lonq)

    latq = np.clip(np.asarray(lat, dtype=float), -MAX_MERC_LAT, MAX_MERC_LAT)
    fi = (lonq - lons[0]) / dlon
    fj = (latq - lats[0]) / dlat
    return (nearest if method == "nearest" else bilinear)(vals, fi, fj)


def _attr(attrs: Mapping[str, Any], key: str) -> Any:
    for k in (f"GRIB_{key}", key):
        if k in attrs:
            return attrs[k]
    raise KeyError(f"grid attribute {key!r} missing")


@dataclass(frozen=True)
class ProjectedGrid:
    """A projected GRIB grid: pyproj projection plus the (x, y) of grid point (0, 0)."""

    proj: Proj
    x0: float
    y0: float
    dx: float
    dy: float
    nx: int
    ny: int

    def index(self, lon: np.ndarray, lat: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
        """Lon/lat (degrees) -> fractional grid indices (fi along x, fj along y)."""
        x, y = self.proj(np.asarray(lon, dtype=float), np.asarray(lat, dtype=float))
        return (np.asarray(x) - self.x0) / self.dx, (np.asarray(y) - self.y0) / self.dy


def _norm_lon(lon: float) -> float:
    return (float(lon) + 180.0) % 360.0 - 180.0


def _build_projected_grid(key: tuple[tuple[str, Any], ...]) -> ProjectedGrid:
    attrs = dict(key)
    grid_type = _attr(attrs, "gridType")
    radius = float(attrs.get("earth_radius", DEFAULT_EARTH_RADIUS))
    if grid_type == "lambert":
        proj = Proj(
            proj="lcc",
            lat_1=float(_attr(attrs, "Latin1InDegrees")),
            lat_2=float(_attr(attrs, "Latin2InDegrees")),
            lat_0=float(_attr(attrs, "LaDInDegrees")),
            lon_0=_norm_lon(_attr(attrs, "LoVInDegrees")),
            R=radius,
            units="m",
        )
    elif grid_type == "polar_stereographic":
        proj = Proj(
            proj="stere",
            lat_0=90.0,
            lat_ts=float(_attr(attrs, "LaDInDegrees")),
            lon_0=_norm_lon(_attr(attrs, "orientationOfTheGridInDegrees")),
            R=radius,
            units="m",
        )
    else:
        raise ValueError(f"unsupported projected grid type {grid_type!r}")
    if int(attrs.get("GRIB_iScansNegatively", 0)) != 0 or int(attrs.get("GRIB_jScansPositively", 1)) != 1:
        raise ValueError("only iScansNegatively=0, jScansPositively=1 grids are supported")
    x0, y0 = proj(
        _norm_lon(_attr(attrs, "longitudeOfFirstGridPointInDegrees")),
        float(_attr(attrs, "latitudeOfFirstGridPointInDegrees")),
    )
    return ProjectedGrid(
        proj=proj,
        x0=float(x0),
        y0=float(y0),
        dx=float(_attr(attrs, "DxInMetres")),
        dy=float(_attr(attrs, "DyInMetres")),
        nx=int(_attr(attrs, "Nx")),
        ny=int(_attr(attrs, "Ny")),
    )


# pyproj objects should not be shared between threads (FastAPI renders tiles in a
# thread pool), so the cache is per thread. A handful of grids exist, so it stays tiny.
_local = threading.local()
_GRID_KEYS = frozenset(
    {
        "gridType", "Nx", "Ny", "DxInMetres", "DyInMetres", "LaDInDegrees", "LoVInDegrees",
        "Latin1InDegrees", "Latin2InDegrees", "orientationOfTheGridInDegrees",
        "latitudeOfFirstGridPointInDegrees", "longitudeOfFirstGridPointInDegrees",
        "iScansNegatively", "jScansPositively", "earth_radius",
    }
)  # fmt: skip


def projected_grid(attrs: Mapping[str, Any]) -> ProjectedGrid:
    """Build (cached per thread) the projection of a GRIB grid from its keys."""
    key = tuple(sorted((k, v) for k, v in attrs.items() if k.removeprefix("GRIB_") in _GRID_KEYS))
    cache: dict = _local.__dict__.setdefault("grids", {})
    grid = cache.get(key)
    if grid is None:
        if len(cache) >= 16:
            cache.clear()
        grid = cache[key] = _build_projected_grid(key)
    return grid


def projected_sampler(attrs: Mapping[str, Any]):
    """``callable(lon, lat) -> (fi, fj)`` fractional grid indices for a projected GRIB grid."""
    return projected_grid(attrs).index


EDGE_SIDES = frozenset({"west", "east", "south", "north"})
EDGE_EPS = 1e-6


def edge_mask_outside(
    fi: np.ndarray, fj: np.ndarray, nx: int, ny: int, edge_mask: Mapping[str, int]
) -> np.ndarray:
    """True where a sample at fractional indices (fi, fj) touches a masked edge strip.

    ``edge_mask`` maps a side to a number of grid cells: ``{"east": 10}`` masks the columns
    ``nx-10 .. nx-1``. Any sample whose bilinear stencil reaches into a masked column/row is
    masked, i.e. ``fi > nx - 1 - cells`` for the east side. Grids have ``jScansPositively = 1``,
    so row 0 is the south edge. A tolerance of ``EDGE_EPS`` cells absorbs projection round-off
    (PROJ builds differ by ~1e-9 cells at exact grid points).
    """
    fi = np.asarray(fi, dtype=float)
    fj = np.asarray(fj, dtype=float)
    out = np.zeros(np.broadcast(fi, fj).shape, dtype=bool)
    for side, cells in edge_mask.items():
        if side not in EDGE_SIDES:
            raise ValueError(f"unknown edge side {side!r}; expected one of {sorted(EDGE_SIDES)}")
        c = int(cells)
        if c <= 0:
            continue
        if side == "east":
            out |= fi > nx - 1 - c + EDGE_EPS
        elif side == "west":
            out |= fi < c - EDGE_EPS
        elif side == "north":
            out |= fj > ny - 1 - c + EDGE_EPS
        else:  # south
            out |= fj < c - EDGE_EPS
    return out


def sample_projected(
    da: xr.DataArray,
    lon: np.ndarray,
    lat: np.ndarray,
    method: str = "bilinear",
    edge_mask: Mapping[str, int] | None = None,
) -> np.ndarray:
    """Sample a projected grid; points outside it, or inside a masked edge strip, are NaN."""
    grid = projected_grid(da.attrs)
    vals = np.asarray(da.transpose("y", "x").values)
    if vals.shape != (grid.ny, grid.nx):
        raise ValueError(f"field shape {vals.shape} does not match grid Ny×Nx {(grid.ny, grid.nx)}")
    fi, fj = grid.index(lon, lat)
    out = (nearest if method == "nearest" else bilinear)(vals, fi, fj)
    if edge_mask:
        out[edge_mask_outside(fi, fj, grid.nx, grid.ny, edge_mask)] = np.nan
    return out


def is_projected(da: xr.DataArray) -> bool:
    return da.attrs.get("wogm_grid") == "projected"


def sample(
    da: xr.DataArray,
    lon: np.ndarray,
    lat: np.ndarray,
    method: str = "bilinear",
    edge_mask: Mapping[str, int] | None = None,
) -> np.ndarray:
    """Sample any supported grid at lon/lat points (picks the sampler from the DataArray).

    ``edge_mask`` (projected grids only) blanks strips of grid cells along the grid edges.
    """
    if is_projected(da):
        return sample_projected(da, lon, lat, method, edge_mask)
    return sample_latlon(da, lon, lat, method)


# ---------------------------------------------------------------- known grids, tile overlap (M8a)

# Grid keys of the NOAA DAFS 3 km grids as reported by eccodes for records of 2026-12-10.
# They let the app decide whether a tile touches a product's domain *before* any download.
KNOWN_GRIDS: dict[str, dict[str, Any]] = {
    "dafs_conus": {  # Lambert conformal, GTG v4 + IFI v2 CONUS (GTG-N uses the same grid)
        "GRIB_gridType": "lambert",
        "GRIB_Nx": 1799,
        "GRIB_Ny": 1059,
        "GRIB_DxInMetres": 3000.0,
        "GRIB_DyInMetres": 3000.0,
        "GRIB_LaDInDegrees": 38.5,
        "GRIB_LoVInDegrees": 262.5,
        "GRIB_Latin1InDegrees": 38.5,
        "GRIB_Latin2InDegrees": 38.5,
        "GRIB_latitudeOfFirstGridPointInDegrees": 21.138123,
        "GRIB_longitudeOfFirstGridPointInDegrees": 237.280472,
        "GRIB_iScansNegatively": 0,
        "GRIB_jScansPositively": 1,
        "GRIB_shapeOfTheEarth": 6,
        "earth_radius": DEFAULT_EARTH_RADIUS,
        "wogm_grid": "projected",
    },
    "dafs_ak": {  # north polar stereographic, IFI v2 Alaska
        "GRIB_gridType": "polar_stereographic",
        "GRIB_Nx": 1299,
        "GRIB_Ny": 919,
        "GRIB_DxInMetres": 3000.0,
        "GRIB_DyInMetres": 3000.0,
        "GRIB_LaDInDegrees": 60.0,
        "GRIB_orientationOfTheGridInDegrees": 225.0,
        "GRIB_latitudeOfFirstGridPointInDegrees": 41.612949,
        "GRIB_longitudeOfFirstGridPointInDegrees": 185.117126,
        "GRIB_iScansNegatively": 0,
        "GRIB_jScansPositively": 1,
        "GRIB_shapeOfTheEarth": 6,
        "earth_radius": DEFAULT_EARTH_RADIUS,
        "wogm_grid": "projected",
    },
}

_border_lock = threading.Lock()
_borders: dict[str, tuple[np.ndarray, np.ndarray]] = {}


def _grid_border_lonlat(grid_id: str) -> tuple[np.ndarray, np.ndarray]:
    """Lon (-180..180) / lat of every grid point on the outer ring of a known grid (cached)."""
    with _border_lock:
        hit = _borders.get(grid_id)
        if hit is not None:
            return hit
        g = _build_projected_grid(tuple(sorted(KNOWN_GRIDS[grid_id].items())))  # private Proj
        i = np.arange(g.nx, dtype=float)
        j = np.arange(g.ny, dtype=float)
        fi = np.concatenate([i, np.full(g.ny, g.nx - 1.0), i[::-1], np.zeros(g.ny)])
        fj = np.concatenate([np.zeros(g.nx), j, np.full(g.nx, g.ny - 1.0), j[::-1]])
        lon, lat = g.proj(g.x0 + fi * g.dx, g.y0 + fj * g.dy, inverse=True)
        out = ((np.asarray(lon) + 180.0) % 360.0 - 180.0, np.asarray(lat))
        _borders[grid_id] = out
        return out


def _tile_bounds(z: int, x: int, y: int) -> tuple[float, float, float, float]:
    """(west, south, east, north) of an XYZ (Web Mercator) tile in degrees."""
    n = 1 << z
    if not (z >= 0 and 0 <= x < n and 0 <= y < n):
        raise ValueError(f"tile {z}/{x}/{y} out of range")

    def lat(t: float) -> float:
        return float(np.degrees(np.arctan(np.sinh(np.pi * (1.0 - 2.0 * t)))))

    return x / n * 360.0 - 180.0, lat((y + 1) / n), (x + 1) / n * 360.0 - 180.0, lat(y / n)


def tile_intersects_grid(grid: str | Mapping[str, Any] | None, z: int, x: int, y: int) -> bool:
    """Whether XYZ tile ``z/x/y`` overlaps a projected grid (from constants; no field needed).

    ``grid`` is a :data:`KNOWN_GRIDS` id (or its attrs mapping; ``None`` = global grid -> True).
    The tile overlaps the grid iff (a) a point of the grid's outer ring lies inside the tile
    (every grid point on the ring is tested, i.e. 3 km spacing, so a crossing edge cannot slip
    between samples on any tile up to z7 except for a sliver under one cell), or (b) the tile
    lies entirely inside the grid, tested with its centre and corners in grid index space.
    """
    if grid is None:
        return True
    grid_id = grid if isinstance(grid, str) else _known_id(grid)
    if grid_id is None:
        return True  # unknown grid: never skip
    west, south, east, north = _tile_bounds(z, x, y)
    lon, lat = _grid_border_lonlat(grid_id)
    if np.any((lon >= west) & (lon <= east) & (lat >= south) & (lat <= north)):
        return True
    g = projected_grid(KNOWN_GRIDS[grid_id])
    qlon = np.array([(west + east) / 2, west, east, west, east])
    qlat = np.array([(south + north) / 2, south, south, north, north])
    fi, fj = g.index(qlon, qlat)
    inside = np.isfinite(fi) & np.isfinite(fj) & (fi >= 0) & (fi <= g.nx - 1) & (fj >= 0) & (fj <= g.ny - 1)
    return bool(inside.any())


def _known_id(attrs: Mapping[str, Any]) -> str | None:
    for gid, known in KNOWN_GRIDS.items():
        if all(attrs.get(k) == v for k, v in known.items() if k.startswith("GRIB_")):
            return gid
    return None


def matches_known_grid(attrs: Mapping[str, Any], grid_id: str, tol: float = 1e-4) -> bool:
    """True when a loaded field's grid keys match the constants of ``grid_id`` (within ``tol``)."""
    for k, v in KNOWN_GRIDS[grid_id].items():
        if not k.startswith("GRIB_") or k not in attrs:
            continue
        a = attrs[k]
        if isinstance(v, float):
            if abs(float(a) - v) > tol:
                return False
        elif a != v:
            return False
    return True
