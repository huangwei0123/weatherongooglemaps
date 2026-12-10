"""Render XYZ (Google/OSM, Web Mercator) PNG tiles from a lat/lon DataArray."""

from __future__ import annotations

import io

import matplotlib
import numpy as np
import xarray as xr
from PIL import Image

from wogm.layers import Layer

TILE_SIZE = 256
MAX_MERC_LAT = 85.05112877980659  # latitude where Web Mercator y = ±pi


def check_tile(z: int, x: int, y: int) -> None:
    if z < 0:
        raise ValueError(f"zoom must be >= 0, got {z}")
    n = 1 << z
    if not (0 <= x < n and 0 <= y < n):
        raise ValueError(f"tile {z}/{x}/{y} out of range")


def _merc_y_to_lat(t: np.ndarray | float) -> np.ndarray:
    """Fractional tile-row position t in [0, 1] (0 = north edge) -> latitude in degrees."""
    return np.degrees(np.arctan(np.sinh(np.pi * (1.0 - 2.0 * np.asarray(t, dtype=float)))))


def tile_bounds(z: int, x: int, y: int) -> tuple[float, float, float, float]:
    """(west, south, east, north) of an XYZ tile in degrees."""
    check_tile(z, x, y)
    n = 1 << z
    west = x / n * 360.0 - 180.0
    east = (x + 1) / n * 360.0 - 180.0
    north = float(_merc_y_to_lat(y / n))
    south = float(_merc_y_to_lat((y + 1) / n))
    return west, south, east, north


def tile_lonlat(z: int, x: int, y: int, size: int = TILE_SIZE) -> tuple[np.ndarray, np.ndarray]:
    """Longitude and latitude of each pixel centre, as (size, size) arrays (row 0 = north)."""
    check_tile(z, x, y)
    n = 1 << z
    frac = (np.arange(size) + 0.5) / size
    lon1d = (x + frac) / n * 360.0 - 180.0
    lat1d = _merc_y_to_lat((y + frac) / n)
    lon, lat = np.meshgrid(lon1d, lat1d)
    return lon, lat


def _coord(da: xr.DataArray, *names: str) -> str:
    for name in names:
        if name in da.dims:
            return name
    raise ValueError(f"DataArray has none of the dims {names}: {da.dims}")


def sample(da: xr.DataArray, lon: np.ndarray, lat: np.ndarray) -> np.ndarray:
    """Bilinear sample of a regular lat/lon grid at the given points.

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
        nlon = lons.size + 1
        lonq = np.mod(np.asarray(lon, dtype=float) - lons[0], 360.0) + lons[0]
    else:
        nlon = lons.size
        lonq = np.asarray(lon, dtype=float)
        # bring query longitudes into the grid's convention
        lonq = np.where(lonq < lons[0], lonq + 360.0, lonq)
        lonq = np.where(lonq > lons[-1], lonq - 360.0, lonq)

    latq = np.clip(np.asarray(lat, dtype=float), -MAX_MERC_LAT, MAX_MERC_LAT)
    fi = (lonq - lons[0]) / dlon
    fj = (latq - lats[0]) / dlat
    eps = 1e-9
    outside = (fi < -eps) | (fi > nlon - 1 + eps) | (fj < -eps) | (fj > lats.size - 1 + eps)

    i0 = np.clip(np.floor(fi).astype(int), 0, nlon - 2)
    j0 = np.clip(np.floor(fj).astype(int), 0, lats.size - 2)
    wx = np.clip(fi - i0, 0.0, 1.0)
    wy = np.clip(fj - j0, 0.0, 1.0)
    v00 = vals[j0, i0]
    v01 = vals[j0, i0 + 1]
    v10 = vals[j0 + 1, i0]
    v11 = vals[j0 + 1, i0 + 1]
    out = (1 - wy) * ((1 - wx) * v00 + wx * v01) + wy * ((1 - wx) * v10 + wx * v11)
    out[outside] = np.nan
    return out


def colorize(values: np.ndarray, layer: Layer) -> np.ndarray:
    """Map physical values (already transformed) to an RGBA uint8 array; NaN -> alpha 0."""
    cmap = matplotlib.colormaps[layer.cmap]
    norm = np.clip((values - layer.vmin) / (layer.vmax - layer.vmin), 0.0, 1.0)
    finite = np.isfinite(values)
    rgba = cmap(np.where(finite, norm, 0.0), bytes=True)
    # Pixels carry full alpha; the layer's display opacity is applied by the map overlay.
    rgba[..., 3] = np.where(finite, 255, 0).astype(np.uint8)
    return rgba


def encode_png(rgba: np.ndarray) -> bytes:
    buf = io.BytesIO()
    Image.fromarray(rgba, mode="RGBA").save(buf, format="PNG", optimize=False)
    return buf.getvalue()


def render_tile(da: xr.DataArray, layer: Layer, z: int, x: int, y: int, size: int = TILE_SIZE) -> bytes:
    """Render one XYZ tile as RGBA PNG bytes."""
    lon, lat = tile_lonlat(z, x, y, size)
    values = layer.transform(sample(da, lon, lat))
    return encode_png(colorize(values, layer))


__all__ = [
    "TILE_SIZE",
    "MAX_MERC_LAT",
    "check_tile",
    "tile_bounds",
    "tile_lonlat",
    "sample",
    "colorize",
    "encode_png",
    "render_tile",
]
