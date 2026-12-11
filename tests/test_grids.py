"""Projected (DAFS Lambert / polar stereographic) and lat/lon samplers (offline)."""

from __future__ import annotations

import numpy as np
import pytest

from tests.conftest import AK_ATTRS, CONUS_ATTRS, make_global_field, make_lcc_field
from wogm import grids
from wogm.render import tile_lonlat

# Corner lat/lon (deg N, deg E) of the real grids as reported by eccodes for DAFS records of
# 2026-12-10, at full precision, with their (i, j) grid indices.
CONUS_CORNERS = [
    ((21.138123000000004, 237.28047200000003), (0, 0)),
    ((21.140546625419137, 287.7102815089707), (1798, 0)),
    ((47.83862349881542, 225.90452026573686), (0, 1058)),
    ((47.84219502248866, 299.08280722816215), (1798, 1058)),
]
AK_CORNERS = [
    ((41.612949, 185.117126), (0, 0)),
    ((51.72555953400505, 231.526897024759), (1298, 0)),
    ((55.60544810098394, 156.43684261143042), (0, 918)),
    ((76.3376569531758, 244.2242628421437), (1298, 918)),
]


@pytest.mark.parametrize(("attrs", "corners"), [(CONUS_ATTRS, CONUS_CORNERS), (AK_ATTRS, AK_CORNERS)])
def test_corners_map_to_grid_indices(attrs, corners):
    to_index = grids.projected_sampler(attrs)
    for (lat, lon), (i, j) in corners:
        for lon_conv in (lon, lon - 360.0):  # 0..360 and -180..180 conventions
            fi, fj = to_index(np.array([lon_conv]), np.array([lat]))
            assert fi[0] == pytest.approx(i, abs=1e-6)
            assert fj[0] == pytest.approx(j, abs=1e-6)


@pytest.mark.parametrize(
    ("attrs", "corners"),
    [(CONUS_ATTRS, CONUS_CORNERS), (AK_ATTRS, AK_CORNERS)],
)
def test_corners_six_decimals_within_a_metre(attrs, corners):
    # The plan's 6-decimal corners agree to ~1e-4 cells (0.1 m on a 3 km grid).
    to_index = grids.projected_sampler(attrs)
    for (lat, lon), (i, j) in corners:
        fi, fj = to_index(np.array([round(lon, 6)]), np.array([round(lat, 6)]))
        assert fi[0] == pytest.approx(i, abs=1e-3) and fj[0] == pytest.approx(j, abs=1e-3)


def test_synthetic_lcc_latitude_reproduced_on_tile():
    da = make_lcc_field(step=10, value="lat")
    lon, lat = tile_lonlat(4, 3, 5)  # 112.5-90 W, 41-56 N; southern part inside CONUS
    got = grids.sample(da, lon, lat)
    inside = np.isfinite(got)
    assert 0.2 < inside.mean() < 1.0  # partly inside, partly north of the domain
    assert np.nanmax(np.abs(got - lat)) < 0.05
    # the domain edge is the top grid row, so the NaN pixels are the northern ones
    assert lat[~inside].min() > lat[inside].min()


def test_points_over_europe_are_nan():
    da = make_lcc_field(step=10, value="1.0")
    lon = np.array([2.35, 13.4, -3.7, 10.0])  # Paris, Berlin, Madrid, Norway
    lat = np.array([48.85, 52.5, 40.4, 60.0])
    assert np.all(np.isnan(grids.sample(da, lon, lat)))
    assert np.all(np.isnan(grids.sample(da, lon, lat, method="nearest")))


def test_inside_constant_field():
    da = make_lcc_field(step=10, value="7.0")
    got = grids.sample(da, np.array([-97.5, -80.0]), np.array([38.5, 30.0]))
    assert np.allclose(got, 7.0)


def test_bilinear_and_nearest():
    vals = np.array([[0.0, 10.0], [20.0, 30.0]])
    assert grids.bilinear(vals, np.array([0.5]), np.array([0.5]))[0] == pytest.approx(15.0)
    assert grids.nearest(vals, np.array([0.6]), np.array([0.4]))[0] == 10.0
    assert np.isnan(grids.bilinear(vals, np.array([1.5]), np.array([0.0]))[0])
    assert np.isnan(grids.nearest(vals, np.array([-0.6]), np.array([0.0]))[0])


def test_shape_mismatch_rejected():
    da = make_lcc_field(step=10, value="1.0")
    da.attrs["GRIB_Nx"] = 5
    with pytest.raises(ValueError):
        grids.sample(da, np.array([-97.5]), np.array([38.5]))


def test_unsupported_grid_type():
    attrs = dict(CONUS_ATTRS, GRIB_gridType="mercator")
    with pytest.raises(ValueError):
        grids.projected_grid(attrs)


def test_latlon_dispatch_unchanged(global_field):
    got = grids.sample(global_field, np.array([10.0]), np.array([45.0])) - 273.15
    assert got[0] == pytest.approx(45.0)
    assert not grids.is_projected(make_global_field())


# ---------------------------------------------------------------- edge mask (M5c)


def _grid_point_lonlat(da, i: np.ndarray, j: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    g = grids.projected_grid(da.attrs)
    return g.proj(g.x0 + i * g.dx, g.y0 + j * g.dy, inverse=True)


@pytest.mark.parametrize("method", ["bilinear", "nearest"])
def test_edge_mask_east_blanks_last_columns(method):
    da = make_lcc_field(step=10, value="1.0")  # 180 x 106 cells
    nx, ny = da.sizes["x"], da.sizes["y"]
    ii, jj = np.meshgrid(np.arange(nx, dtype=float), np.array([1.0, ny // 2, ny - 2]))
    lon, lat = _grid_point_lonlat(da, ii, jj)
    got = grids.sample(da, lon, lat, method, edge_mask={"east": 10})
    assert np.all(np.isnan(got[:, nx - 10 :]))  # last 10 columns masked
    assert np.allclose(got[:, : nx - 10], 1.0)  # everything else keeps its value
    unmasked = grids.sample(da, lon, lat, method)
    assert np.allclose(unmasked, 1.0)


def test_edge_mask_other_sides_and_errors():
    fi = np.array([0.0, 2.9, 3.0, 50.0, 96.0, 97.1])
    fj = np.array([50.0, 50.0, 50.0, 0.5, 50.0, 50.0])
    out = grids.edge_mask_outside(fi, fj, nx=100, ny=100, edge_mask={"west": 3, "east": 3, "south": 1})
    assert out.tolist() == [True, True, False, True, False, True]
    assert not grids.edge_mask_outside(fi, fj, 100, 100, {"north": 0}).any()
    with pytest.raises(ValueError):
        grids.edge_mask_outside(fi, fj, 100, 100, {"up": 3})


# ---------------------------------------------------------------- tile / domain overlap (M8a)


@pytest.mark.parametrize(
    ("grid", "zxy", "expected"),
    [
        ("dafs_conus", (4, 3, 5), True),  # western US, partly north of the domain
        ("dafs_conus", (4, 8, 8), False),  # Africa / South Atlantic ("2/4/8/8" = fhr 2, z4 x8 y8)
        ("dafs_conus", (0, 0, 0), True),  # the whole grid lies inside the world tile
        ("dafs_conus", (7, 29, 48), True),  # Kansas: tile entirely inside the grid
        ("dafs_conus", (4, 0, 0), False),  # Bering Sea / Siberia
        ("dafs_conus", (5, 4, 13), True),  # Pacific off California: the slanted west edge crosses it
        ("dafs_conus", (5, 2, 12), False),  # Pacific, 1000 km further west
        ("dafs_ak", (4, 0, 4), True),  # western Alaska (the AK grid crosses the antimeridian)
        ("dafs_ak", (4, 15, 4), True),  # Aleutians west of 180
        ("dafs_ak", (4, 4, 6), False),  # CONUS
        (None, (4, 8, 8), True),  # global grid
    ],
)
def test_tile_intersects_grid(grid, zxy, expected):
    assert grids.tile_intersects_grid(grid, *zxy) is expected


def test_tile_intersects_grid_accepts_attrs():
    assert grids.tile_intersects_grid(CONUS_ATTRS, 4, 3, 5) is True
    assert grids.tile_intersects_grid(CONUS_ATTRS, 4, 8, 8) is False
    assert grids.tile_intersects_grid({"GRIB_gridType": "unknown"}, 4, 8, 8) is True  # never skip
    with pytest.raises(ValueError):
        grids.tile_intersects_grid("dafs_conus", 2, 4, 8)


@pytest.mark.parametrize("grid_id", ["dafs_conus", "dafs_ak"])
def test_tile_intersects_has_no_false_negatives(grid_id):
    """Brute force: every tile in which a full-size constant field samples to a value must be
    reported as intersecting (z2-z5, 32x32 samples per tile)."""
    attrs = grids.KNOWN_GRIDS[grid_id]
    da = make_lcc_field(step=1, value="1.0") if grid_id == "dafs_conus" else None
    if da is None:
        import xarray as xr

        da = xr.DataArray(
            np.ones((attrs["GRIB_Ny"], attrs["GRIB_Nx"]), dtype=np.float32), dims=("y", "x"), attrs=attrs
        )
    hits = skipped_with_data = 0
    for z in range(2, 6):
        n = 1 << z
        for x in range(n):
            for y in range(n):
                lon, lat = tile_lonlat(z, x, y, size=32)
                has_data = bool(np.isfinite(grids.sample(da, lon, lat, "nearest")).any())
                inter = grids.tile_intersects_grid(grid_id, z, x, y)
                hits += inter
                skipped_with_data += has_data and not inter
    assert skipped_with_data == 0
    assert 0 < hits < 0.2 * sum(4**z for z in range(2, 6))  # most of the world is skipped


def test_known_grid_matches_loaded_attrs():
    assert grids.matches_known_grid(CONUS_ATTRS, "dafs_conus")
    assert grids.matches_known_grid(dict(CONUS_ATTRS, GRIB_LoVInDegrees=262.50001), "dafs_conus")
    assert not grids.matches_known_grid(dict(CONUS_ATTRS, GRIB_Nx=1800), "dafs_conus")
    assert not grids.matches_known_grid(AK_ATTRS, "dafs_conus")
