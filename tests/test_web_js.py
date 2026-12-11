"""Runs the front-end unit tests (tests/web/*.test.mjs, Node's built-in test runner) when Node 22+
is installed; skipped otherwise. No npm packages are used."""

from __future__ import annotations

import re
import shutil
import subprocess
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parent.parent
JS_TESTS = sorted((ROOT / "tests" / "web").glob("*.test.mjs"))


def _node() -> str | None:
    node = shutil.which("node")
    if node is None:
        return None
    out = subprocess.run([node, "--version"], capture_output=True, text=True, timeout=30).stdout
    m = re.match(r"v(\d+)\.", out.strip())
    # Node 22+ runs the web/*.js ES modules without a package.json ("type": "module" detection)
    return node if m and int(m.group(1)) >= 22 else None


@pytest.mark.skipif(_node() is None, reason="Node.js 22+ not installed")
def test_web_js_unit_tests() -> None:
    assert JS_TESTS, "no tests/web/*.test.mjs found"
    proc = subprocess.run(
        [_node(), "--test", *map(str, JS_TESTS)],
        cwd=ROOT,
        capture_output=True,
        text=True,
        encoding="utf-8",
        timeout=120,
    )
    assert proc.returncode == 0, proc.stdout + proc.stderr
    assert re.search(r"\bfail 0$", proc.stdout, re.M), proc.stdout
