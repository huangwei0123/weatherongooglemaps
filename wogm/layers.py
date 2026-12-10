"""Layer registry: name -> source, GRIB selector, forecast hours, levels, units, colour scale, legend."""

from __future__ import annotations

from collections.abc import Callable
from dataclasses import dataclass, field
from typing import Any

import matplotlib
import numpy as np

from wogm.sources import GFS_FHRS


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
    source: str = "gfs"  # key into wogm.sources.SOURCES
    fhrs: tuple[int, ...] = GFS_FHRS
    levels: tuple[str, ...] | None = None  # flight levels such as "FL340"; None = surface layer
    default_level: str | None = None
    bins: tuple[float, ...] | None = None  # discrete legend edges (M4a); None = continuous vmin..vmax
    transform: Callable[[np.ndarray], np.ndarray] = field(default=identity, repr=False)

    def legend_dict(self) -> dict[str, Any]:
        """Short legend description embedded in /api/layers."""
        if self.bins is not None:
            return {"type": "bins", "bins": list(self.bins)}
        return {"type": "continuous", "range": [self.vmin, self.vmax]}

    def to_dict(self) -> dict[str, Any]:
        return {
            "name": self.name,
            "title": self.title,
            "source": self.source,
            "var": self.var,
            "level": self.level,
            "levels": list(self.levels) if self.levels is not None else None,
            "default_level": self.default_level,
            "fhrs": list(self.fhrs),
            "units": self.units,
            "range": [self.vmin, self.vmax],
            "cmap": self.cmap,
            "alpha": self.alpha,
            "legend": self.legend_dict(),
        }


def _hex(rgba: Any) -> str:
    r, g, b = (int(round(float(c) * 255)) for c in rgba[:3])
    return f"#{r:02x}{g:02x}{b:02x}"


def legend(layer: Layer, n_stops: int = 9) -> dict[str, Any]:
    """Colour stops for a layer's legend, using the same colormap and normalisation as the renderer.

    Continuous layers get ``n_stops`` evenly spaced stops from vmin to vmax
    (values outside the range are clipped to the end colours). Binned layers
    get one stop per bin edge.
    """
    cmap = matplotlib.colormaps[layer.cmap]
    if layer.bins is not None:
        values = [float(v) for v in layer.bins]
    else:
        values = [float(v) for v in np.linspace(layer.vmin, layer.vmax, max(2, n_stops))]
    span = layer.vmax - layer.vmin
    stops = [{"value": v, "color": _hex(cmap(min(1.0, max(0.0, (v - layer.vmin) / span))))} for v in values]
    return {
        "name": layer.name,
        "title": layer.title,
        "units": layer.units,
        "type": "bins" if layer.bins is not None else "continuous",
        "stops": stops,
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
