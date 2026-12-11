"""Layer registry: name -> source, GRIB selector, forecast hours, levels, units, colour scale, legend."""

from __future__ import annotations

import os
from collections.abc import Callable
from dataclasses import dataclass, field
from typing import Any

import matplotlib
import numpy as np

from wogm.sources import DAFS_GTG_FHRS, DAFS_IFI_FHRS, GFS_FHRS


def kelvin_to_celsius(v: np.ndarray) -> np.ndarray:
    return v - 273.15


def identity(v: np.ndarray) -> np.ndarray:
    return v


def fraction_to_percent(v: np.ndarray) -> np.ndarray:
    return v * 100.0


def flight_levels(lo: int, hi: int, step: int = 10) -> tuple[str, ...]:
    """``flight_levels(10, 30)`` -> ``("FL010", "FL020", "FL030")``."""
    return tuple(f"FL{fl:03d}" for fl in range(lo, hi + 1, step))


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
    # Binned layers: one colour (and label) per bin; bin k covers [bins[k], bins[k+1]).
    # Values below bins[0] are transparent. Without colours, bins take colours from ``cmap``.
    colors: tuple[str, ...] | None = None
    labels: tuple[str, ...] | None = None
    transparent_below: float | None = None  # continuous layers: values below this are transparent
    valid_max: float | None = None  # values above this (e.g. reserved/missing codes) are transparent
    resample: str = "bilinear"  # "nearest" for categorical fields
    product: str | None = None  # DAFS product key ("gtg", "ifi"); None for GFS
    attribution: str = "NOAA GFS"
    # Projected grids only: grid cells along ``edge_mask_sides`` ("west", "east", "south",
    # "north") drawn transparent, to hide boundary artefacts of the upstream model (M5c).
    edge_mask_cells: int = 0
    edge_mask_sides: tuple[str, ...] = ("east",)
    transform: Callable[[np.ndarray], np.ndarray] = field(default=identity, repr=False)

    def edge_mask(self) -> dict[str, int]:
        """``{side: cells}`` for the sampler; empty when nothing is masked."""
        if self.edge_mask_cells <= 0:
            return {}
        return {side: self.edge_mask_cells for side in self.edge_mask_sides}

    def cache_name(self) -> str:
        """Directory name for this layer's rendered tiles. Render options that change the pixels
        (the edge mask) are part of it, so tiles rendered with other settings are never reused:
        ``gtg_edr@e12`` for a 12-cell east mask, plain ``t2m`` without one."""
        mask = self.edge_mask()
        if not mask:
            return self.name
        return self.name + "@" + "".join(f"{side[0]}{cells}" for side, cells in sorted(mask.items()))

    def legend_dict(self) -> dict[str, Any]:
        """Short legend description embedded in /api/layers."""
        if self.bins is not None:
            out: dict[str, Any] = {"type": "bins", "bins": list(self.bins)}
            if self.labels is not None:
                out["labels"] = list(self.labels)
            return out
        return {"type": "continuous", "range": [self.vmin, self.vmax]}

    def bin_colors(self) -> list[str]:
        """Hex colour per bin (explicit ``colors`` or sampled from ``cmap``)."""
        if self.bins is None:
            return []
        if self.colors is not None:
            return list(self.colors)
        cmap = matplotlib.colormaps[self.cmap]
        span = self.vmax - self.vmin
        return [_hex(cmap(min(1.0, max(0.0, (v - self.vmin) / span)))) for v in self.bins]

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
            "product": self.product,
            "attribution": self.attribution,
            "edge_mask": self.edge_mask() or None,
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
        stops = [{"value": float(v), "color": c} for v, c in zip(layer.bins, layer.bin_colors(), strict=True)]
        if layer.labels is not None:
            for stop, label in zip(stops, layer.labels, strict=True):
                stop["label"] = label
    else:
        values = [float(v) for v in np.linspace(layer.vmin, layer.vmax, max(2, n_stops))]
        span = layer.vmax - layer.vmin
        stops = [
            {"value": v, "color": _hex(cmap(min(1.0, max(0.0, (v - layer.vmin) / span))))} for v in values
        ]
    out: dict[str, Any] = {
        "name": layer.name,
        "title": layer.title,
        "units": layer.units,
        "type": "bins" if layer.bins is not None else "continuous",
        "stops": stops,
    }
    if layer.transparent_below is not None:
        out["transparent_below"] = layer.transparent_below
    return out


def _env_int(name: str, default: int, lo: int = 0, hi: int = 200) -> int:
    raw = os.environ.get(name, "").strip()
    if not raw:
        return default
    try:
        value = int(raw)
    except ValueError as exc:
        raise ValueError(f"{name} must be an integer, got {raw!r}") from exc
    if not (lo <= value <= hi):
        raise ValueError(f"{name} must be in {lo}..{hi}, got {value}")
    return value


# Width (grid cells, 3 km each) of the transparent strip along the DAFS GTG eastern boundary.
# Measured band width 9-12 cells (see the gtg_edr comment); 0 disables the mask.
GTG_EAST_EDGE_MASK_CELLS = _env_int("WOGM_GTG_EAST_EDGE_MASK", 12)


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
    # NOAA DAFS GTG v4: combined (CAT + MWT + CIT) eddy dissipation rate per level, CONUS 3 km.
    # Bins = AWC GFA turbulence thresholds for medium aircraft, EDR x 100 = light 15,
    # moderate 20, severe 44, extreme 79 (https://aviationweather.gov/gfa/help/?page=turb).
    "gtg_edr": Layer(
        name="gtg_edr",
        title="Turbulence (GTG, EDR)",
        var="EDPARM",
        level="m above mean sea level",
        units="m^(2/3) s^-1",
        vmin=0.0,
        vmax=1.0,
        cmap="YlOrRd",
        alpha=0.7,
        source="dafs",
        product="gtg",
        fhrs=DAFS_GTG_FHRS,
        levels=flight_levels(10, 450),
        default_level="FL340",
        bins=(0.15, 0.20, 0.44, 0.79),
        colors=("#7cc8f0", "#f2d024", "#f07818", "#c01c6c"),
        labels=("light", "moderate", "severe", "extreme"),
        attribution="NOAA/NWS DAFS (GTG v4, IFI v2)",
        # DAFS GTG eastern-boundary band (round-2 evaluation: 45 % >= light in col -1 vs 1-4 %
        # inside, f001 FL340). Re-measured 2026-12-11 (WORKLOG M5c): runs 2026121018/19/23 f001
        # FL340 have 38-41 % >= light in col -1, decaying to the 6-9 % baseline by col -9..-12;
        # run 2026121114 showed no band. GTG-N (gtgn t2300z) had none, so M4b keeps 0.
        edge_mask_cells=GTG_EAST_EDGE_MASK_CELLS,
        edge_mask_sides=("east",),
    ),
    # NOAA DAFS IFI v2 icing probability (0-1 in the GRIB, shown as %), CONUS 3 km.
    "ifi_prob": Layer(
        name="ifi_prob",
        title="Icing probability (IFI)",
        var="ICPRB",
        level="m above mean sea level",
        units="%",
        vmin=0.0,
        vmax=100.0,
        cmap="YlGnBu",
        alpha=0.7,
        source="dafs",
        product="ifi",
        fhrs=DAFS_IFI_FHRS,
        levels=flight_levels(10, 300),
        default_level="FL100",
        transparent_below=5.0,
        attribution="NOAA/NWS DAFS (GTG v4, IFI v2)",
        transform=fraction_to_percent,
    ),
    # NOAA DAFS IFI v2 icing severity, GRIB2 code table 4.228:
    # 0 none, 1 trace, 2 light, 3 moderate, 4 severe (5 = reserved, 15 = missing).
    # https://www.nco.ncep.noaa.gov/pmb/docs/grib2/grib2_doc/grib2_table4-228.shtml
    "ifi_sev": Layer(
        name="ifi_sev",
        title="Icing severity (IFI)",
        var="ICESEV",
        level="m above mean sea level",
        units="category",
        vmin=0.0,
        vmax=4.0,
        cmap="Blues",
        alpha=0.7,
        source="dafs",
        product="ifi",
        fhrs=DAFS_IFI_FHRS,
        levels=flight_levels(10, 300),
        default_level="FL100",
        bins=(1.0, 2.0, 3.0, 4.0),
        colors=("#c7e3f7", "#7fb3e8", "#2f6fd6", "#6a1fb0"),
        labels=("trace", "light", "moderate", "severe"),
        valid_max=4.0,
        resample="nearest",
        attribution="NOAA/NWS DAFS (GTG v4, IFI v2)",
    ),
}


def get_layer(name: str) -> Layer:
    try:
        return LAYERS[name]
    except KeyError:
        raise KeyError(f"unknown layer {name!r}") from None
