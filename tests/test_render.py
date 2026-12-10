from __future__ import annotations

import io

import numpy as np
import pytest
import xarray as xr
from PIL import Image

from wogm.layers import LAYERS
from wogm.render import MAX_MERC_LAT, render_tile, sample, tile_bounds, tile_lonlat


def test_tile_000_covers_world():
    west, south, east, north = tile_bounds(0, 0, 0)
    assert west == pytest.approx(-180.0)
    assert east == pytest.approx(180.0)
    assert north == pytest.approx(MAX_MERC_LAT)
    assert south == pytest.approx(-MAX_MERC_LAT)
    lon, lat = tile_lonlat(0, 0, 0)
    assert lon.shape == lat.shape == (256, 256)
    # pixel centres lie strictly inside and span nearly the full range
    assert -180.0 < lon.min() < -179.0 and 179.0 < lon.max() < 180.0
    assert lat[0, 0] > lat[-1, 0]  # row 0 is north


@pytest.mark.parametrize(
    ("z", "x", "y", "expected"),
    [
        (1, 0, 0, (-180.0, 0.0, 0.0, MAX_MERC_LAT)),
        (1, 1, 1, (0.0, -MAX_MERC_LAT, 180.0, 0.0)),
        (2, 1, 1, (-90.0, 0.0, 0.0, 66.51326044311186)),
        (2, 2, 1, (0.0, 0.0, 90.0, 66.51326044311186)),
    ],
)
def test_known_tile_corners(z, x, y, expected):
    assert tile_bounds(z, x, y) == pytest.approx(expected, abs=1e-9)


def test_out_of_range_tile():
    with pytest.raises(ValueError):
        tile_bounds(1, 2, 0)
    with pytest.raises(ValueError):
        tile_lonlat(2, 0, -1)


def test_sample_wraps_longitude_and_bilinear(global_field):
    # field value in °C equals latitude, independent of longitude
    lon = np.array([-179.5, -0.25, 0.0, 359.9, 179.75])
    lat = np.array([10.5, -20.25, 0.0, 45.0, -60.0])
    got = sample(global_field, lon, lat) - 273.15
    np.testing.assert_allclose(got, lat, atol=1e-9)


def test_sample_longitude_gradient_across_dateline():
    lat = np.array([10.0, -10.0])
    lon = np.arange(0.0, 360.0, 1.0)
    values = np.repeat(np.cos(np.radians(lon))[None, :], 2, axis=0)
    da = xr.DataArray(values, coords={"latitude": lat, "longitude": lon}, dims=("latitude", "longitude"))
    q = np.array([359.5, -0.5, 180.0, -90.0])
    got = sample(da, q, np.zeros_like(q))
    expected = [
        0.5 * (np.cos(np.radians(359.0)) + 1.0),
        0.5 * (np.cos(np.radians(359.0)) + 1.0),
        -1.0,
        0.0,
    ]
    np.testing.assert_allclose(got, expected, atol=1e-12)


def test_sample_clips_latitude(global_field):
    got = sample(global_field, np.array([0.0]), np.array([89.9])) - 273.15
    assert got[0] == pytest.approx(MAX_MERC_LAT)


def test_render_synthetic_png(global_field):
    png = render_tile(global_field, LAYERS["t2m"], 0, 0, 0)
    im = Image.open(io.BytesIO(png))
    assert im.size == (256, 256)
    assert im.mode == "RGBA"
    arr = np.asarray(im)
    assert (arr[..., 3] == 255).all()
    # value in °C equals latitude: the north edge clips to +40 (red), the south edge to -40 (blue)
    top, bottom = arr[0, 128], arr[-1, 128]
    assert top[0] > top[2]
    assert bottom[2] > bottom[0]


def test_nan_is_transparent():
    da = xr.DataArray(
        np.full((181, 360), np.nan),
        coords={"latitude": np.arange(90.0, -90.5, -1.0), "longitude": np.arange(0.0, 360.0, 1.0)},
        dims=("latitude", "longitude"),
    )
    arr = np.asarray(Image.open(io.BytesIO(render_tile(da, LAYERS["t2m"], 1, 0, 0))))
    assert arr.shape == (256, 256, 4)
    assert (arr[..., 3] == 0).all()


def test_regional_grid_outside_is_nan():
    lat = np.arange(20.0, 60.5, 0.5)
    lon = np.arange(230.0, 300.5, 0.5)  # 130W..60W in 0..360 convention
    da = xr.DataArray(
        np.ones((lat.size, lon.size)),
        coords={"latitude": lat, "longitude": lon},
        dims=("latitude", "longitude"),
    )
    got = sample(da, np.array([-100.0, 0.0]), np.array([40.0, 40.0]))
    assert got[0] == pytest.approx(1.0)
    assert np.isnan(got[1])
