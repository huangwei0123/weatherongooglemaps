from __future__ import annotations

import httpx
import numpy as np
import pytest
import xarray as xr

from wogm import awc


@pytest.fixture(autouse=True)
def no_awc_network(monkeypatch):
    """Tests stay offline: the shared AWC client fails loudly unless a test installs its own mock."""

    def refuse(request: httpx.Request) -> httpx.Response:
        raise AssertionError(f"unexpected AWC network request in tests: {request.url}")

    monkeypatch.setattr(awc, "client", awc.AwcClient(transport=httpx.MockTransport(refuse)))


def make_global_field(fill: float | None = None) -> xr.DataArray:
    """Synthetic 1-degree global field shaped like GFS (lat 90..-90, lon 0..359), in Kelvin.

    Value = 273.15 + latitude (so °C == latitude) unless ``fill`` is given.
    """
    lat = np.arange(90.0, -90.5, -1.0)
    lon = np.arange(0.0, 360.0, 1.0)
    if fill is None:
        values = 273.15 + np.repeat(lat[:, None], lon.size, axis=1)
    else:
        values = np.full((lat.size, lon.size), fill)
    return xr.DataArray(
        values, coords={"latitude": lat, "longitude": lon}, dims=("latitude", "longitude"), name="t2m"
    )


@pytest.fixture
def global_field() -> xr.DataArray:
    return make_global_field()


# Grid keys of the NOAA DAFS CONUS 3 km Lambert conformal grid (eccodes, 2026-12-10).
CONUS_ATTRS: dict = {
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
    "earth_radius": 6371229.0,
    "wogm_grid": "projected",
}

# Grid keys of the NOAA DAFS Alaska IFI 3 km polar stereographic grid (eccodes, 2026-12-10).
AK_ATTRS: dict = {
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
    "earth_radius": 6371229.0,
    "wogm_grid": "projected",
}


def make_lcc_field(step: int = 10, value: str = "lat") -> xr.DataArray:
    """A coarse copy of the CONUS Lambert grid (every ``step``-th 3 km point, same first point).

    ``value="lat"``: each point holds its own latitude; otherwise a float constant.
    """
    from pyproj import Proj

    attrs = dict(CONUS_ATTRS)
    nx = (CONUS_ATTRS["GRIB_Nx"] - 1) // step + 1
    ny = (CONUS_ATTRS["GRIB_Ny"] - 1) // step + 1
    attrs.update(GRIB_Nx=nx, GRIB_Ny=ny, GRIB_DxInMetres=3000.0 * step, GRIB_DyInMetres=3000.0 * step)
    if value == "lat":
        p = Proj(proj="lcc", lat_1=38.5, lat_2=38.5, lat_0=38.5, lon_0=-97.5, R=6371229.0)
        x0, y0 = p(237.280472 - 360.0, 21.138123)
        xx, yy = np.meshgrid(x0 + np.arange(nx) * 3000.0 * step, y0 + np.arange(ny) * 3000.0 * step)
        _, lat = p(xx, yy, inverse=True)
        values = lat.astype(np.float32)
    else:
        values = np.full((ny, nx), float(value), dtype=np.float32)
    return xr.DataArray(values, dims=("y", "x"), attrs=attrs, name="synthetic_lcc")
