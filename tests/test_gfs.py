from __future__ import annotations

from datetime import UTC, datetime
from pathlib import Path

import httpx
import pytest

from wogm import gfs

FIXTURE = Path(__file__).parent / "fixtures" / "sample.idx"


def test_parse_idx_fixture_ranges():
    entries = gfs.parse_idx(FIXTURE.read_text())
    assert len(entries) == 9
    first = entries[0]
    assert (first.num, first.var, first.level, first.date) == ("577", "WEASD", "surface", "2026120918")
    assert first.start == 400955742
    assert first.end == 401538893 - 1

    t2m = gfs.find_entry(entries, "TMP", "2 m above ground")
    assert t2m.start == 402249307
    assert t2m.end == 403124961 - 1
    assert t2m.range_header == "bytes=402249307-403124960"
    assert t2m.end - t2m.start + 1 == 875654  # ~0.87 MB as seen on NOMADS

    last = entries[-1]
    assert (last.var, last.level) == ("UGRD", "10 m above ground")
    assert last.end is None
    assert last.range_header == "bytes=406600696-"


def test_parse_idx_subrecords_share_offset():
    text = "\n".join(
        [
            "1:0:d=2026120900:PRMSL:mean sea level:anl:",
            "2.1:100:d=2026120900:UGRD:10 m above ground:anl:",
            "2.2:100:d=2026120900:VGRD:10 m above ground:anl:",
            "3:250:d=2026120900:TMP:2 m above ground:anl:",
        ]
    )
    e = gfs.parse_idx(text)
    assert [x.end for x in e] == [99, 249, 249, None]


def test_find_entry_missing():
    with pytest.raises(KeyError):
        gfs.find_entry(gfs.parse_idx(FIXTURE.read_text()), "TMP", "500 mb")


def test_malformed_idx():
    with pytest.raises(ValueError):
        gfs.parse_idx("garbage line")


def test_paths_and_urls(tmp_path):
    run = datetime(2026, 12, 9, 18, tzinfo=UTC)
    assert gfs.run_id(run) == "2026120918"
    assert gfs.parse_run_id("2026120918") == run
    assert gfs.aws_idx_url(run, 0) == (
        "https://noaa-gfs-bdp-pds.s3.amazonaws.com/gfs.20261209/18/atmos/gfs.t18z.pgrb2.0p25.f000.idx"
    )
    assert gfs.field_path(run, 0, "TMP", "2 m above ground", tmp_path) == (
        tmp_path / "gfs" / "2026120918" / "TMP_2m_f000.grib2"
    )
    assert gfs.level_slug("500 mb") == "500mb"
    params = gfs._nomads_params(run, 3, "TMP", "2 m above ground")
    assert params == {
        "dir": "/gfs.20261209/18/atmos",
        "file": "gfs.t18z.pgrb2.0p25.f003",
        "var_TMP": "on",
        "lev_2_m_above_ground": "on",
    }


@pytest.mark.parametrize("bad", ["202612091", "2026120917", "latest"])
def test_parse_run_id_rejects(bad):
    with pytest.raises(ValueError):
        gfs.parse_run_id(bad)


def test_cycle_floor():
    assert gfs._cycle_floor(datetime(2026, 12, 9, 17, 59, tzinfo=UTC)) == datetime(
        2026, 12, 9, 12, tzinfo=UTC
    )


def test_local_runs(tmp_path):
    for name in ["2026120900", "2026120912", "notarun"]:
        (tmp_path / "gfs" / name).mkdir(parents=True)
    assert gfs.local_runs(tmp_path) == ["2026120912", "2026120900"]


def _mock_client(monkeypatch, handler):
    monkeypatch.setattr(gfs, "_client", lambda: httpx.Client(transport=httpx.MockTransport(handler)))


EXPIRED_HTML = "<h1>Request for old data</h1><p>This data has expired and is no longer available. </p>"
FUTURE_HTML = "<h1>Request for future data</h1><p>This data is not yet available. </p>"


@pytest.mark.parametrize(
    ("nomads_status", "nomads_body"),
    [(404, "not found"), (403, FUTURE_HTML), (403, EXPIRED_HTML)],
)
def test_fetch_field_run_not_found(monkeypatch, tmp_path, nomads_status, nomads_body):
    def handler(request: httpx.Request) -> httpx.Response:
        if request.url.host == "noaa-gfs-bdp-pds.s3.amazonaws.com":
            return httpx.Response(404, text="NoSuchKey")
        return httpx.Response(nomads_status, text=nomads_body)

    _mock_client(monkeypatch, handler)
    with pytest.raises(gfs.RunNotFound):
        gfs.fetch_field(datetime(2030, 1, 1, 0, tzinfo=UTC), data_dir=tmp_path)


@pytest.mark.parametrize(
    ("aws_status", "nomads_status", "nomads_body"),
    [
        (503, 404, "not found"),  # AWS outage: not proof the run is missing
        (404, 500, "server error"),  # NOMADS outage
        (404, 403, "<p>You have been blocked</p>"),  # throttling, not a missing run
    ],
)
def test_fetch_field_other_errors_are_not_run_not_found(
    monkeypatch, tmp_path, aws_status, nomads_status, nomads_body
):
    def handler(request: httpx.Request) -> httpx.Response:
        if request.url.host == "noaa-gfs-bdp-pds.s3.amazonaws.com":
            return httpx.Response(aws_status)
        return httpx.Response(nomads_status, text=nomads_body)

    _mock_client(monkeypatch, handler)
    with pytest.raises(RuntimeError) as info:
        gfs.fetch_field(datetime(2030, 1, 1, 0, tzinfo=UTC), data_dir=tmp_path)
    assert not isinstance(info.value, gfs.RunNotFound)


@pytest.mark.parametrize(
    ("spec", "expected"),
    [
        ("0-48:3", list(range(0, 49, 3))),
        ("24", [24]),
        ("0,6,12", [0, 6, 12]),
        ("0-6", [0, 1, 2, 3, 4, 5, 6]),
        ("12,0-6:6", [0, 6, 12]),
    ],
)
def test_parse_fhrs(spec, expected):
    assert gfs.parse_fhrs(spec) == expected


@pytest.mark.parametrize("bad", ["", "a", "6-0", "0-48:0", "0-48:3:1"])
def test_parse_fhrs_rejects(bad):
    with pytest.raises(ValueError):
        gfs.parse_fhrs(bad)


def test_manifest_round_trip(tmp_path):
    fields = [{"var": "TMP", "level": "2 m above ground"}]
    assert gfs.read_manifest("2026121012", tmp_path) is None
    m = gfs.write_manifest("2026121012", [6, 0, 3], fields, tmp_path)
    assert m == {"run": "2026121012", "fhrs": [0, 3, 6], "fields": fields}
    path = tmp_path / "gfs" / "2026121012" / "manifest.json"
    assert path.is_file()
    assert gfs.read_manifest("2026121012", tmp_path) == m
    # a second fetch merges hours and fields instead of overwriting
    more = [{"var": "UGRD", "level": "250 mb"}]
    m2 = gfs.write_manifest("2026121012", [3, 48], fields + more, tmp_path)
    assert m2["fhrs"] == [0, 3, 6, 48]
    assert m2["fields"] == fields + more
    assert gfs.read_manifest("2026121012", tmp_path) == m2


def test_latest_manifest_skips_runs_without_one(tmp_path):
    gfs.write_manifest("2026121006", [0], [], tmp_path)
    (tmp_path / "gfs" / "2026121012").mkdir(parents=True)  # newer run, no manifest
    (tmp_path / "gfs" / "2026121000").mkdir(parents=True)
    assert gfs.latest_manifest(tmp_path)["run"] == "2026121006"
    (tmp_path / "gfs" / "2026121012" / "manifest.json").write_text("not json")
    assert gfs.latest_manifest(tmp_path)["run"] == "2026121006"
    assert gfs.latest_manifest(tmp_path / "empty") is None


def test_cli_fetch_fhrs_writes_manifest(monkeypatch, tmp_path, capsys):
    run = datetime(2026, 12, 10, 12, tzinfo=UTC)
    asked: list[int] = []

    def fake_latest(fhr=0, **kwargs):
        asked.append(fhr)
        return run

    def fake_fetch(run_, fhr, var, level, data_dir=None):
        if fhr == 6:
            raise RuntimeError("upstream 503")
        p = gfs.field_path(run_, fhr, var, level, tmp_path)
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_bytes(b"GRIB")
        return p

    monkeypatch.setattr(gfs, "DATA_DIR", tmp_path)
    monkeypatch.setattr(gfs, "latest_run", fake_latest)
    monkeypatch.setattr(gfs, "fetch_field", fake_fetch)
    rc = gfs.main(["fetch", "--latest", "--fhrs", "0-9:3", "--var", "TMP", "--level", "2 m above ground"])
    assert rc == 1  # f006 failed
    assert asked == [9]  # latest run must already have the last requested hour
    assert capsys.readouterr().out.strip() == "2026121012"
    m = gfs.read_manifest("2026121012", tmp_path)
    assert m["fhrs"] == [0, 3, 9]
    assert m["fields"] == [{"var": "TMP", "level": "2 m above ground"}]


@pytest.mark.parametrize("newline", ["\n", "\r\n", "\r"])
def test_parse_idx_any_line_endings(newline):
    """CRLF (e.g. a Windows checkout without .gitattributes) or CR line endings parse like LF."""
    lf = FIXTURE.read_bytes().decode("ascii").replace("\r\n", "\n")
    text = lf.replace("\n", newline)
    assert ("\r" in text) == (newline != "\n")
    entries = gfs.parse_idx(text)
    assert entries == gfs.parse_idx(lf)
    assert len(entries) == 9
    assert all("\r" not in (e.forecast + e.level + e.var) for e in entries)
    assert gfs.find_entry(entries, "TMP", "2 m above ground").range_header == "bytes=402249307-403124960"
