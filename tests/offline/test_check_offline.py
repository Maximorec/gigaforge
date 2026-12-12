"""Regression tests for the provider-free gate; no real sockets or credentials."""

import json
import subprocess
import sys
from pathlib import Path

import pytest

from scripts import check_offline as gate


def test_private_workspace(tmp_path, monkeypatch):
    root, target = tmp_path / "repo", tmp_path / "src"
    for folder in ("ci", "gigaforge", "scripts", "tests"):
        (root / folder).mkdir(parents=True)
    (root / "pyproject.toml").write_text("")
    (root / ".env").write_text("EXAMPLE=unwanted")
    (root / "gigaforge/.gigaforge.env").write_text("EXAMPLE=unwanted")
    (root / "gigaforge/module.py").write_text("ok = True")
    gate.copy_sources(root, target)
    assert (target / "gigaforge/module.py").read_text() == "ok = True"
    assert not (target / ".env").exists()
    assert not (target / "gigaforge/.gigaforge.env").exists()

    monkeypatch.setenv("GIGAFORGE_AUTH_KEY", "synthetic")
    monkeypatch.setenv("PYTEST_ADDOPTS", "--collect-only")
    child = gate.environment(tmp_path)
    assert Path(child["HOME"]) == tmp_path / "home"
    assert "GIGAFORGE_AUTH_KEY" not in child and "PYTEST_ADDOPTS" not in child


def test_guard_records_swallowed_attempt_without_network(tmp_path):
    child = gate.environment(tmp_path)
    script = """
import sys
try:
    sys.audit("socket.connect", None, ("example.invalid", 0))
except RuntimeError:
    pass
"""
    subprocess.run([sys.executable, "-c", script], env=child, cwd=tmp_path, check=True, timeout=10)
    assert (tmp_path / "guard/network-attempt").read_text() == "socket.connect"


@pytest.mark.parametrize(
    "names", [[], ["planner", "coder"], ["planner", "coder", "reviewer", "coder"]]
)
def test_bad_cli_catalog_is_rejected(names):
    raw = json.dumps({"agents": [{"name": name} for name in names]}).encode()
    with pytest.raises(ValueError):
        gate.check_catalog(raw)


@pytest.mark.parametrize("cases", ["", "<testcase/><testcase><skipped/></testcase>"])
def test_empty_or_partially_skipped_gate_fails(tmp_path, cases):
    report = tmp_path / "report.xml"
    report.write_text(f"<testsuite>{cases}</testsuite>")
    with pytest.raises(ValueError):
        gate.check_report(report)
