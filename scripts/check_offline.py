"""Run GigaForge's provider-free regression gates. See docs/OFFLINE_CHECKS.md."""

from __future__ import annotations

import argparse
import json
import os
import shutil
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PROTOCOL = ("cli_live_commands", "provider_protocol", "provider_tls_settings")
NATIVE = (
    "vitality_integration",
    "equilibrium_integration",
    "economy_integration",
    "conductor_integration",
    "continuity_integration",
    "symbiosis_integration",
    "energetics_integration",
    "parallel_tools",
    "observation_cache",
    "observation_cache_wiring",
    *PROTOCOL,
    "document_figures",
    "document_quality",
    "synapse_context",
    "qml_tokens",
)
SOURCE_SUFFIXES = {".py", ".qml", ".js", ".html", ".frag", ".qsb", ".ico", ".png"}


def copy_sources(root: Path, target: Path) -> None:
    """Importing gigaforge loads .env near the package as well as in HOME and cwd."""
    for name in ("gigaforge", "scripts", "tests", "ci"):
        directory = root / name
        if directory.is_symlink() or not directory.is_dir():
            raise ValueError(f"Expected a source directory: {name}")
        for src in directory.rglob("*"):
            rel = src.relative_to(root)
            if src.suffix not in SOURCE_SUFFIXES or any(p.startswith(".") for p in rel.parts):
                continue
            if src.is_symlink() or not src.is_file():
                raise ValueError(f"Expected a regular source file: {rel}")
            dst = target / rel
            dst.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(src, dst)
    project = root / "pyproject.toml"
    if project.is_symlink() or not project.is_file():
        raise ValueError("Expected a regular pyproject.toml")
    shutil.copyfile(project, target / project.name)


def environment(base: Path) -> dict[str, str]:
    home = base / "home"
    home.mkdir()
    guard = base / "guard"
    guard.mkdir()
    shutil.copyfile(ROOT / "ci/network_guard.py", guard / "sitecustomize.py")
    # Do not forward provider credentials, pytest addopts, user plugins or Git overrides.
    return {
        "PATH": os.environ["PATH"],
        "HOME": str(home),
        "TMPDIR": str(base),
        "PYTHONPATH": str(guard),
        "PYTHONUTF8": "1",
        "PYTHONNOUSERSITE": "1",
        "PYTEST_DISABLE_PLUGIN_AUTOLOAD": "1",
        "GIGAFORGE_SKIP_BROWSER_TESTS": "1",
        "GIT_CONFIG_NOSYSTEM": "1",
        "GIT_CONFIG_GLOBAL": os.devnull,
        "GIT_ALLOW_PROTOCOL": "file",
        "GIT_TERMINAL_PROMPT": "0",
        "PIP_NO_INDEX": "1",
        "UV_OFFLINE": "1",
    }


def check_catalog(raw: bytes) -> None:
    rows = json.loads(raw)["agents"]
    names = {row["name"] for row in rows}
    if not {"planner", "coder", "reviewer"} <= names or len(names) != len(rows):
        raise ValueError("Missing or duplicate agents in CLI JSON")
    print(f"CLI: {len(names)} distinct agents", flush=True)


def check_report(report: Path) -> None:
    results = ET.parse(report)
    if not results.findall(".//testcase") or results.find(".//skipped") is not None:
        raise ValueError(f"Empty or skipped tests in {report.name}")


def run(suite: str, base: Path) -> None:
    src = base / "src"
    copy_sources(ROOT, src)
    env = environment(base)

    def invoke(*args: str, capture: bool = False) -> bytes:
        print("+", *args, flush=True)
        result = subprocess.run(
            args,
            cwd=src,
            env=env,
            check=True,
            timeout=360,
            stdout=subprocess.PIPE if capture else None,
        )
        if (base / "guard/network-attempt").exists():
            raise RuntimeError("A Python test attempted a network operation")
        return result.stdout or b""

    def pytest(name: str, *args: str) -> None:
        report = base / f"{name}.xml"
        invoke(sys.executable, "-m", "pytest", "-q", "-ra", f"--junitxml={report}", *args)
        check_report(report)

    if suite in ("default", "python"):
        check_catalog(
            invoke(sys.executable, "-m", "gigaforge.cli", "agents", "--json", capture=True)
        )
        pytest("offline", "--confcutdir=tests/offline", "tests/offline")

    if suite in ("default", "python", "protocol"):
        names = PROTOCOL if suite == "protocol" else NATIVE
        env["GIGAFORGE_RUNTIME_PROFILE"] = "native"
        pytest("native", "--noconftest", *(f"tests/test_{name}.py" for name in names))

    if suite in ("default", "js"):
        scripts = sorted((src / "scripts").glob("test_*.js"))
        if not scripts:
            raise ValueError("No JavaScript checks found")
        for script in scripts:
            invoke("node", str(script.relative_to(src)))
        print(f"JavaScript: {len(scripts)} scripts passed", flush=True)

    if suite == "qt":
        env.update(QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software")
        components = sorted((src / "tests").glob("test_*_qml.py"))
        if not components:
            raise ValueError("No QML components found")
        pytest(
            "qt",
            "--noconftest",
            "tests/test_qml_jubilee_r10.py",
            *(str(test.relative_to(src)) for test in components),
        )


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--suite",
        choices=["default", "python", "protocol", "js", "qt"],
        default="default",
        help="Default: Python (including protocol) + JavaScript. Qt needs ci/qt.lock.",
    )
    args = parser.parse_args()
    try:
        with tempfile.TemporaryDirectory(prefix="gigaforge-offline-") as directory:
            run(args.suite, Path(directory))
    except (OSError, ValueError, RuntimeError, subprocess.SubprocessError) as error:
        parser.exit(1, f"Offline check failed: {error}\n")


if __name__ == "__main__":
    main()
