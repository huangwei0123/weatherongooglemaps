from __future__ import annotations

import numpy as np
import pytest
import xarray as xr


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
