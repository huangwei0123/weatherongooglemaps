"""NOAA DAFS ingest: idx parsing, FL -> level matching, URLs, fhr rules, range fetch (offline)."""

from __future__ import annotations

from datetime import UTC, datetime
from pathlib import Path

import httpx
import numpy as np
import pytest

from wogm import dafs
from wogm.gfs import RunNotFound, parse_idx

FIXTURES = Path(__file__).parent / "fixtures"
RUN = datetime(2026, 12, 10, 0, tzinfo=UTC)
CIT = "var discipline=0 master_table=2 parmcat=19 parm=50"
ICESEV = "var discipline=0 master_table=2 parmcat=19 parm=37"


@pytest.fixture
def gtg_entries():
    return parse_idx((FIXTURES / "dafs_gtg_sample.idx").read_text())


@pytest.fixture
def ifi_entries():
    return parse_idx((FIXTURES / "dafs_ifi_sample.idx").read_text())


def test_parse_idx_with_spaces_in_var(gtg_entries):
    assert len(gtg_entries) == 11
    cit = [e for e in gtg_entries if e.var == CIT]
    assert len(cit) == 4
    assert cit[0].level == "30 m above mean sea level"
    assert gtg_entries[0].var == "MXEDPRM" and gtg_entries[0].level == "entire atmosphere"
    last = gtg_entries[-1]
    assert last.var == CIT and last.level == "15240 m above mean sea level"
    assert last.end is None and last.range_header == "bytes=167344802-"


@pytest.mark.parametrize(
    ("var", "fl", "level", "start", "end"),
    [
        ("EDPARM", "FL340", "10363 m above mean sea level", 39968592, 41052031),  # int(ft*0.3048)
        ("EDPARM", 10, "304 m above mean sea level", 1925435, 39968591),
        ("EDPARM", "1", "30 m above mean sea level", 1385668, 1925434),
        ("EDPARM", "fl500", "15240 m above mean sea level", 56691477, 57700817),
        ("CIT", "FL010", "304 m above mean sea level", 142456792, 167096477),
        (CIT, "FL490", "14935 m above mean sea level", 167096478, 167344801),
    ],
)
def test_find_level_gtg(gtg_entries, var, fl, level, start, end):
    e = dafs.find_level(gtg_entries, var, fl)
    assert e.level == level and e.start == start and e.end == end


@pytest.mark.parametrize(
    ("var", "fl", "level"),
    [
        ("ICPRB", "FL005", "152.4 m above mean sea level"),  # one-decimal style
        ("ICPRB", "FL010", "304.8 m above mean sea level"),
        ("ICPRB", "FL100", "3048 m above mean sea level"),
        ("SIPD", "FL100", "3048 m above mean sea level"),
        ("ICESEV", "FL100", "3048 m above mean sea level"),
        (ICESEV, "FL300", "9144 m above mean sea level"),
    ],
)
def test_find_level_ifi(ifi_entries, var, fl, level):
    e = dafs.find_level(ifi_entries, var, fl)
    assert e.level == level and e.var == dafs.resolve_var(var)


def test_find_level_missing(gtg_entries, ifi_entries):
    with pytest.raises(KeyError):
        dafs.find_level(gtg_entries, "EDPARM", "FL360")  # not in the trimmed fixture
    with pytest.raises(KeyError):
        dafs.find_level(ifi_entries, "EDPARM", "FL100")
    with pytest.raises(KeyError):
        dafs.find_level(gtg_entries, "MXEDPRM", "FL340")  # column record has no height


def test_find_column(gtg_entries):
    e = dafs.find_column(gtg_entries, "MXEDPRM")
    assert e.start == 0 and e.end == 1385667


def test_fl_conversion():
    assert dafs.fl_to_level_m("FL340") == pytest.approx(10363.2)
    assert dafs.fl_to_level_m(5) == pytest.approx(152.4)
    assert dafs.parse_fl("fl050") == 50
    for bad in ("FL", "340ft", "FL9999", "-10"):
        with pytest.raises(ValueError):
            dafs.parse_fl(bad)
    assert dafs.level_metres("152.4 m above mean sea level") == 152.4
    assert dafs.level_metres("entire atmosphere") is None


def test_urls_flat_daily_dir():
    base = "https://nomads.ncep.noaa.gov/pub/data/nccf/com/dafs/prod/dafs.20261210/"
    assert dafs.grib_url(RUN, "gtg", 3) == base + "dafs.t00z.gtg.3km.conus.f003.grib2"
    assert dafs.idx_url(RUN.replace(hour=17), "ifi", 18) == base + "dafs.t17z.ifi.3km.conus.f018.grib2.idx"
    assert dafs.idx_url(RUN, "ifi_ak", 1) == base + "dafs.t00z.ifi.3km.ak.f001.grib2.idx"
    with pytest.raises(ValueError):
        dafs.grib_url(RUN, "nope", 0)


def test_fhr_and_run_rules():
    assert dafs.validate_fhr("gtg", 0) == 0
    assert dafs.validate_fhr("gtg", 18) == 18
    assert dafs.validate_fhr("ifi", 1) == 1
    for product, fhr in (("ifi", 0), ("gtg", 19), ("ifi", 19), ("ifi_ak", 0)):
        with pytest.raises(ValueError):
            dafs.validate_fhr(product, fhr)
    dafs.validate_run("gtg", RUN.replace(hour=17))
    with pytest.raises(ValueError):
        dafs.validate_run("ifi_ak", RUN.replace(hour=17))  # Alaska IFI is 3-hourly


def test_var_slug_and_path(tmp_path):
    assert dafs.var_slug("EDPARM") == "EDPARM"
    assert dafs.var_slug(ICESEV) == "ICESEV"
    assert dafs.var_slug("var discipline=0 master_table=2 parmcat=19 parm=99") == (
        "var-discipline-0-master-table-2-parmcat-19-parm-99"
    )
    p = dafs.field_path(RUN, "gtg", 1, "EDPARM", "FL340", tmp_path)
    assert p == tmp_path / "dafs" / "2026121000" / "gtg_EDPARM_FL340_f001.grib2"
    assert dafs.field_path(RUN, "gtg", 1, "MXEDPRM", None, tmp_path).name == "gtg_MXEDPRM_col_f001.grib2"


def _mock_client(handler) -> httpx.Client:
    return httpx.Client(transport=httpx.MockTransport(handler))


def test_fetch_field_uses_one_range_request(tmp_path):
    idx_text = (FIXTURES / "dafs_gtg_sample.idx").read_text()
    seen: list[tuple[str, str | None]] = []
    message = b"GRIB" + b"\0" * 100 + b"7777"

    def handler(req: httpx.Request) -> httpx.Response:
        seen.append((str(req.url), req.headers.get("Range")))
        if req.url.path.endswith(".idx"):
            return httpx.Response(200, text=idx_text)
        return httpx.Response(206, content=message)

    with _mock_client(handler) as client:
        path = dafs.fetch_field(RUN, "gtg", 3, "EDPARM", "FL340", tmp_path, client=client)
        assert path.read_bytes() == message
        assert path.name == "gtg_EDPARM_FL340_f003.grib2"
        assert seen[1] == (dafs.grib_url(RUN, "gtg", 3), "bytes=39968592-41052031")
        # cached: no further requests
        dafs.fetch_field(RUN, "gtg", 3, "EDPARM", "FL340", tmp_path, client=client)
    assert len(seen) == 2


def test_fetch_field_refuses_full_file(tmp_path):
    idx_text = (FIXTURES / "dafs_gtg_sample.idx").read_text()

    def handler(req: httpx.Request) -> httpx.Response:
        if req.url.path.endswith(".idx"):
            return httpx.Response(200, text=idx_text)
        return httpx.Response(200, content=b"GRIB" + b"\0" * 10 + b"7777")  # Range ignored

    with _mock_client(handler) as client, pytest.raises(RuntimeError, match="Range"):
        dafs.fetch_field(RUN, "gtg", 3, "EDPARM", "FL340", tmp_path, client=client)
    assert not list(tmp_path.rglob("*.grib2"))


def test_fetch_field_errors(tmp_path):
    def missing(req: httpx.Request) -> httpx.Response:
        return httpx.Response(404)

    with _mock_client(missing) as client, pytest.raises(RunNotFound):
        dafs.fetch_field(RUN, "ifi", 1, "ICPRB", "FL100", tmp_path, client=client)

    def truncated(req: httpx.Request) -> httpx.Response:
        if req.url.path.endswith(".idx"):
            return httpx.Response(200, text=(FIXTURES / "dafs_ifi_sample.idx").read_text())
        return httpx.Response(206, content=b"GRIB" + b"\0" * 10)  # no end section

    with _mock_client(truncated) as client, pytest.raises(RuntimeError, match="not one complete GRIB"):
        dafs.fetch_field(RUN, "ifi", 1, "ICPRB", "FL100", tmp_path, client=client)

    with pytest.raises(ValueError):  # IFI has no f000; rejected before any request
        dafs.fetch_field(RUN, "ifi", 0, "ICPRB", "FL100", tmp_path, client=_mock_client(missing))


def test_latest_run_steps_back_hourly():
    heads: list[str] = []

    def handler(req: httpx.Request) -> httpx.Response:
        heads.append(req.url.path.rsplit("/", 1)[-1])
        ok = "dafs.t17z." in req.url.path
        return httpx.Response(200 if ok else 404)

    now = datetime(2026, 12, 10, 19, 40, tzinfo=UTC)
    with _mock_client(handler) as client:
        assert dafs.latest_run("gtg", 1, now=now, client=client) == RUN.replace(hour=17)
        assert heads == [
            "dafs.t19z.gtg.3km.conus.f001.grib2.idx",
            "dafs.t18z.gtg.3km.conus.f001.grib2.idx",
            "dafs.t17z.gtg.3km.conus.f001.grib2.idx",
        ]
        heads.clear()
        assert dafs.latest_complete_run(now=now, client=client) == RUN.replace(hour=17)
        assert "dafs.t17z.ifi.3km.conus.f018.grib2.idx" in heads

    def never(req: httpx.Request) -> httpx.Response:
        return httpx.Response(404)

    with _mock_client(never) as client, pytest.raises(RuntimeError, match="no DAFS"):
        dafs.latest_run("gtg", 0, now=now, client=client)


def _write_lambert_grib(path: Path, values: np.ndarray, missing_at: int | None = None) -> None:
    """Tiny synthetic GRIB2 on the DAFS Lambert grid definition (4 x 3 points)."""
    import eccodes

    gid = eccodes.codes_grib_new_from_samples("GRIB2")
    try:
        eccodes.codes_set(gid, "gridDefinitionTemplateNumber", 30)
        for key, val in [
            ("shapeOfTheEarth", 6),
            ("Nx", 4),
            ("Ny", 3),
            ("latitudeOfFirstGridPointInDegrees", 21.138123),
            ("longitudeOfFirstGridPointInDegrees", 237.280472),
            ("LaDInDegrees", 38.5),
            ("LoVInDegrees", 262.5),
            ("DxInMetres", 3000.0),
            ("DyInMetres", 3000.0),
            ("Latin1InDegrees", 38.5),
            ("Latin2InDegrees", 38.5),
            ("iScansNegatively", 0),
            ("jScansPositively", 1),
            ("discipline", 0),
            ("parameterCategory", 19),
            ("parameterNumber", 30),
        ]:
            eccodes.codes_set(gid, key, val)
        vals = np.asarray(values, dtype=float).ravel().copy()
        if missing_at is not None:
            eccodes.codes_set(gid, "bitmapPresent", 1)
            eccodes.codes_set(gid, "missingValue", 9999.0)
            vals[missing_at] = 9999.0
        eccodes.codes_set_values(gid, vals)
        with open(path, "wb") as f:
            eccodes.codes_write(gid, f)
    finally:
        eccodes.codes_release(gid)


def test_open_field_projected_attrs_and_missing(tmp_path):
    path = tmp_path / "syn.grib2"
    _write_lambert_grib(path, np.arange(12) / 10, missing_at=5)
    da = dafs.open_field(path)
    assert da.dims == ("y", "x") and da.shape == (3, 4) and da.dtype == np.float32
    assert np.isnan(da.values[1, 1])
    assert da.values[0, 1] == pytest.approx(0.1) and da.values[2, 3] == pytest.approx(1.1)
    assert da.attrs["wogm_grid"] == "projected"
    assert da.attrs["GRIB_gridType"] == "lambert"
    assert da.attrs["GRIB_LoVInDegrees"] == pytest.approx(262.5)
    assert da.attrs["earth_radius"] == 6371229.0
    assert (da.attrs["GRIB_parameterCategory"], da.attrs["GRIB_parameterNumber"]) == (19, 30)


def test_cli_fetch(monkeypatch, tmp_path, capsys):
    calls = []

    def fake_fetch(run, product, fhr, var, fl, data_dir=None, client=None):
        calls.append((run, product, fhr, var, fl))
        p = tmp_path / "x.grib2"
        p.write_bytes(b"GRIB7777")
        return p

    monkeypatch.setattr(dafs, "latest_run", lambda product, fhr: RUN.replace(hour=18))
    monkeypatch.setattr(dafs, "fetch_field", fake_fetch)
    rc = dafs.main(["fetch", "--latest", "--product", "gtg", "--fhr", "1", "--var", "EDPARM", "--fl", "340"])
    assert rc == 0
    assert capsys.readouterr().out.strip() == "2026121018"
    assert calls == [(RUN.replace(hour=18), "gtg", 1, "EDPARM", "340")]


@pytest.mark.parametrize("name", ["dafs_gtg_sample.idx", "dafs_ifi_sample.idx"])
def test_parse_idx_crlf_fixture(name):
    """A CRLF copy of the fixture (Windows checkout without .gitattributes) parses identically."""
    lf = (FIXTURES / name).read_bytes().decode("ascii").replace("\r\n", "\n")
    crlf = lf.replace("\n", "\r\n")
    assert parse_idx(crlf) == parse_idx(lf)
    entries = parse_idx(crlf)
    assert entries[-1].level.endswith("m above mean sea level")  # no trailing "\r"
    assert all(not e.forecast.endswith("\r") for e in entries)
    level = 10363 if name.startswith("dafs_gtg") else 3048
    assert any(e.level == f"{level} m above mean sea level" for e in entries)
