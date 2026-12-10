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
