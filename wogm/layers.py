"""Layer registry: name -> GRIB selector, units, value transform, colour scale."""

from __future__ import annotations

from collections.abc import Callable
from dataclasses import dataclass, field
from typing import Any

import numpy as np


def kelvin_to_celsius(v: np.ndarray) -> np.ndarray:
    return v - 273.15


def identity(v: np.ndarray) -> np.ndarray:
    return v


@dataclass(frozen=True)
class Layer:
    name: str
    title: str
    var: str  # GRIB idx variable, e.g. "TMP"
    level: str  # GRIB idx level string, e.g. "2 m above ground"
    units: str
    vmin: float
    vmax: float
    cmap: str  # matplotlib colormap name
    alpha: float  # default display opacity used by the front-end overlay
    transform: Callable[[np.ndarray], np.ndarray] = field(default=identity, repr=False)

    def to_dict(self) -> dict[str, Any]:
        return {
            "name": self.name,
            "title": self.title,
            "var": self.var,
            "level": self.level,
            "units": self.units,
            "range": [self.vmin, self.vmax],
            "cmap": self.cmap,
            "alpha": self.alpha,
        }


LAYERS: dict[str, Layer] = {
    "t2m": Layer(
        name="t2m",
        title="Temperature 2 m",
        var="TMP",
        level="2 m above ground",
        units="°C",
        vmin=-40.0,
        vmax=40.0,
        cmap="RdYlBu_r",
        alpha=0.6,
        transform=kelvin_to_celsius,
    ),
}


def get_layer(name: str) -> Layer:
    try:
        return LAYERS[name]
    except KeyError:
        raise KeyError(f"unknown layer {name!r}") from None
