"""Measure the actual Qt fallback sampler and the rail decoration's lifetime."""
from __future__ import annotations

import json
from pathlib import Path

import pytest

_APP = None
QML = Path(__file__).parents[1] / "gigaforge" / "desktop" / "qml"


def test_native_silk_samples_shared_edges_once(monkeypatch):
    pytest.importorskip("PySide6.QtQuick")
    from scripts.benchmark_silk import sample

    monkeypatch.setenv("QT_QPA_PLATFORM", "offscreen")
    monkeypatch.setenv("QT_QUICK_BACKEND", "software")
    results = sample(QML.parents[2])
    assert len({sum(y for _, y in row["points"]) for row in results}) == 4
    for row in results:
        assert row["samples"] == 9 * 53
        points = row["points"]
        assert len(points) == 8 * 3 * 53
        # Each strip emits A forward, B in reverse, then B forward.
        # The next strip must start with exactly that same edge B.
        for start in range(0, len(points), 3 * 53):
            upper = points[start + 53:start + 106]
            stroke = points[start + 106:start + 159]
            assert upper[::-1] == stroke
            if start + 159 < len(points):
                assert points[start + 159:start + 212] == stroke


def test_prism_honors_recovery(tmp_path, monkeypatch):
    global _APP

    pytest.importorskip("PySide6.QtQuick")
    from PySide6.QtCore import QUrl
    from PySide6.QtGui import QGuiApplication
    from PySide6.QtQml import QQmlApplicationEngine

    monkeypatch.setenv("QT_QPA_PLATFORM", "offscreen")
    _APP = QGuiApplication.instance() or QGuiApplication([])
    source = """import QtQuick
import "HERE" as GF

Item {
    width: 1024; height: 740
    GF.AmbientBackdrop {
        id: backdrop
        anchors.fill: parent
        fieldActive: false
        themeName: "jubilee"
        visualSettings: ({renderer: "canvas", quality: "balanced"})
    }
    function probe() {
        const child = name => backdrop.children.find(c => c.objectName === name)
        const field = child("livingField")
        const seam = child("prismSeamLoader")
        field.phase = 2.14
        const moving = seam.active && seam.item && seam.item.phase === field.phase
        const ribbon = seam.item
        if (!ribbon) throw Error("missing seam in native mode")
        const size = [ribbon.children[0].width, ribbon.children[0].height]
        backdrop.motionEnabled = false
        const still = seam.active && seam.item === ribbon && ribbon.phase === 0
        backdrop.railWidth = 38
        const inside = seam.x >= backdrop.railWidth && seam.x + seam.width <= backdrop.railWidth + 20
        backdrop.visualSettings = {renderer:"canvas", safeGraphics:true}
        const safe = !seam.active && !seam.item
        backdrop.visualSettings = {renderer:"canvas", intensity:0}
        const dark = !seam.active && !seam.item
        return JSON.stringify({moving, still, size, inside, safe, dark})
    }
}
"""
    probe = tmp_path / "field_probe.qml"
    probe.write_text(source.replace("HERE", QML.as_uri()), encoding="utf-8")
    engine = QQmlApplicationEngine()
    errors = []
    engine.warnings.connect(lambda warnings: errors.extend(str(w) for w in warnings))
    engine.load(QUrl.fromLocalFile(str(probe)))
    assert engine.rootObjects(), errors
    result = json.loads(engine.rootObjects()[0].probe())
    assert not errors, errors
    assert result["size"] == [32, 512]
    assert all(result[key] for key in ("moving", "still", "inside", "safe", "dark"))
