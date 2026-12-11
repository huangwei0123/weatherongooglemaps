"""Front-end asset checks (offline): PIREP symbol colours match the tile legends, and every icon
referenced by the front-end exists."""

from __future__ import annotations

import re
import xml.etree.ElementTree as ET
from pathlib import Path

import pytest

from wogm.layers import LAYERS

WEB = Path(__file__).resolve().parent.parent / "web"
IMG = WEB / "img"
SVG_NS = "{http://www.w3.org/2000/svg}"
OUTLINE = "#1b1b1b"  # the dark contrast outline drawn under every symbol

# PIREP hazard -> tile layer whose legend categories the symbols share
HAZARD_LAYER = {"turb": "gtg_edr", "ice": "ifi_sev"}


def _legend(layer_name: str) -> dict[str, str]:
    layer = LAYERS[layer_name]
    assert layer.labels is not None
    return dict(zip(layer.labels, (c.lower() for c in layer.bin_colors()), strict=True))


def _strokes(svg: Path) -> set[str]:
    root = ET.parse(svg).getroot()
    assert root.tag == f"{SVG_NS}svg"
    return {el.attrib["stroke"].lower() for el in root.iter() if "stroke" in el.attrib}


CASES = [
    (hazard, label, colour)
    for hazard, name in HAZARD_LAYER.items()
    for label, colour in _legend(name).items()
]


def test_expected_categories() -> None:
    assert list(_legend("gtg_edr")) == ["light", "moderate", "severe", "extreme"]
    assert list(_legend("ifi_sev")) == ["trace", "light", "moderate", "severe"]
    assert len(CASES) == 8


@pytest.mark.parametrize(("hazard", "label", "colour"), CASES)
def test_pirep_symbol_colour_matches_legend(hazard: str, label: str, colour: str) -> None:
    svg = IMG / f"pirep-{hazard}-{label}.svg"
    assert svg.is_file(), svg
    strokes = _strokes(svg)
    assert OUTLINE in strokes, "dark outline for contrast"
    assert strokes - {OUTLINE} == {colour}, f"{svg.name}: {strokes}"
    root = ET.parse(svg).getroot()
    assert root.attrib["width"] == root.attrib["height"] == "16"
    # hollow: nothing is filled, so the tile colour shows through
    assert all(el.attrib.get("fill", "none") == "none" for el in root.iter() if el.tag != f"{SVG_NS}svg")


def _referenced_images(text: str) -> set[str]:
    return set(re.findall(r"/img/[\w.-]+\.svg", text))


def test_icons_referenced_by_overlays_js_exist() -> None:
    refs = _referenced_images((WEB / "overlays.js").read_text(encoding="utf-8"))
    assert len(refs) == 8  # every PIREP_ICONS entry is a literal path
    for ref in sorted(refs):
        assert (WEB / ref.lstrip("/")).is_file(), ref


def test_icons_referenced_by_index_html_exist() -> None:
    refs = _referenced_images((WEB / "index.html").read_text(encoding="utf-8"))
    assert len(refs) == 8  # the symbol key shows all categories
    for ref in sorted(refs):
        assert (WEB / ref.lstrip("/")).is_file(), ref


def test_symbol_key_text() -> None:
    html = (WEB / "index.html").read_text(encoding="utf-8")
    assert "Same colour = same category as the tile legend" in html
