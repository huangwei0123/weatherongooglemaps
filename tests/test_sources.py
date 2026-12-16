from __future__ import annotations

from datetime import UTC, datetime

import pytest

from wogm import gfs
from wogm.sources import GFS_FHRS, get_source


def test_gfs_source_rules():
    src = get_source("gfs")
    assert src.fhrs == GFS_FHRS and len(GFS_FHRS) == 17 and GFS_FHRS[-1] == 48
    assert src.validate_run("2026121018") == datetime(2026, 12, 10, 18, tzinfo=UTC)


@pytest.mark.parametrize("bad", ["2026121017", "202612101", "latest", "2026133100"])
def test_gfs_source_rejects(bad):
    with pytest.raises(ValueError):
        get_source("gfs").validate_run(bad)


def test_unknown_source():
    with pytest.raises(KeyError):
        get_source("nope")


def test_manifest_run_age_guard(tmp_path):
    src = get_source("gfs")
    gfs.write_manifest("2026121012", [0, 3], [], tmp_path)
    fresh = src.manifest_run(tmp_path, now=datetime(2026, 12, 11, 0, tzinfo=UTC))
    assert fresh is not None and fresh["run"] == "2026121012"
    assert src.manifest_run(tmp_path, now=datetime(2026, 12, 13, 0, tzinfo=UTC)) is None
