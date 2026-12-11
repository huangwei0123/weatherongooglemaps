"""Render XYZ (Google/OSM, Web Mercator) PNG tiles from a lat/lon or projected DataArray."""

from __future__ import annotations

import io

import matplotlib
import numpy as np
import xarray as xr
from PIL import Image

from wogm import grids
from wogm.grids import MAX_MERC_LAT
from wogm.layers import Layer

TILE_SIZE = 256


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


def sample(da: xr.DataArray, lon: np.ndarray, lat: np.ndarray, method: str = "bilinear") -> np.ndarray:
    """Sample a lat/lon (GFS) or projected (DAFS) grid at the given points; NaN outside the grid.

    Kept here for backwards compatibility; the samplers live in ``wogm.grids``.
    """
    return grids.sample(da, lon, lat, method)


def _hex_to_rgba(color: str) -> tuple[int, int, int, int]:
    c = color.lstrip("#")
    r, g, b = (int(c[k : k + 2], 16) for k in (0, 2, 4))
    a = int(c[6:8], 16) if len(c) == 8 else 255
    return r, g, b, a


def colorize(values: np.ndarray, layer: Layer) -> np.ndarray:
    """Map physical values (already transformed) to an RGBA uint8 array.

    NaN, values below ``layer.transparent_below`` (continuous layers), values
    below the first bin (binned layers) and values above ``layer.valid_max``
    are transparent. Binned layers use one flat colour per bin.
    """
    values = np.asarray(values, dtype=float)
    visible = np.isfinite(values)
    if layer.valid_max is not None:
        visible &= ~(values > layer.valid_max)
    if layer.bins is not None:
        palette = np.array([_hex_to_rgba(c) for c in layer.bin_colors()], dtype=np.uint8)
        k = np.digitize(np.where(np.isfinite(values), values, -np.inf), np.asarray(layer.bins)) - 1
        visible &= k >= 0
        rgba = palette[np.clip(k, 0, len(palette) - 1)]
        rgba[..., 3] = np.where(visible, rgba[..., 3], 0).astype(np.uint8)
        return np.ascontiguousarray(rgba)
    if layer.transparent_below is not None:
        visible &= ~(values < layer.transparent_below)
    cmap = matplotlib.colormaps[layer.cmap]
    norm = np.clip((values - layer.vmin) / (layer.vmax - layer.vmin), 0.0, 1.0)
    rgba = cmap(np.where(visible, norm, 0.0), bytes=True)
    # Pixels carry full alpha; the layer's display opacity is applied by the map overlay.
    rgba[..., 3] = np.where(visible, 255, 0).astype(np.uint8)
    return rgba


def encode_png(rgba: np.ndarray) -> bytes:
    buf = io.BytesIO()
    Image.fromarray(rgba, mode="RGBA").save(buf, format="PNG", optimize=False)
    return buf.getvalue()


def empty_png(size: int = TILE_SIZE) -> bytes:
    """A fully transparent tile (outside a regional grid)."""
    return encode_png(np.zeros((size, size, 4), dtype=np.uint8))


def render_tile(da: xr.DataArray, layer: Layer, z: int, x: int, y: int, size: int = TILE_SIZE) -> bytes:
    """Render one XYZ tile as RGBA PNG bytes."""
    lon, lat = tile_lonlat(z, x, y, size)
    values = layer.transform(grids.sample(da, lon, lat, layer.resample, layer.edge_mask()))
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
    "empty_png",
    "render_tile",
]
