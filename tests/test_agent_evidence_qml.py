"""Drive the real desktop shell with local, synthetic orchestration events."""

from __future__ import annotations

import os
import runpy
import subprocess
import sys
import traceback
from pathlib import Path


def test_agent_evidence_in_desktop(tmp_path):
    import pytest

    pytest.importorskip("PySide6.QtQuick")
    from scripts.check_offline import copy_sources, environment

    src = tmp_path / "src"
    copy_sources(Path(__file__).resolve().parents[1], src)
    env = environment(tmp_path)
    env.update(
        PYTHONPATH=os.pathsep.join((env["PYTHONPATH"], str(src))),
        GIGAFORGE_RUNTIME_PROFILE="native",
        GIGAFORGE_SKIP_MODEL_PROBE="1",
        QT_QPA_PLATFORM="offscreen",
        QT_QUICK_BACKEND="software",
        QT_QUICK_CONTROLS_STYLE="Basic",
    )
    repo = tmp_path / "fixture"
    repo.mkdir()
    process = subprocess.run(
        [sys.executable, str(src / "tests" / Path(__file__).name), str(repo)],
        cwd=src,
        env=env,
        timeout=90,
        capture_output=True,
        encoding="utf-8",
    )
    assert process.returncode == 0, process.stdout + process.stderr
    assert "QML load warning:" not in process.stderr, process.stderr
    assert not (tmp_path / "guard/network-attempt").exists()


def _launch():
    from PySide6.QtCore import Qt, QTimer
    from PySide6.QtGui import QGuiApplication
    from PySide6.QtQml import qmlEngine
    from PySide6.QtQuick import QQuickWindow
    from PySide6.QtTest import QTest

    app = QGuiApplication([])
    failures = []
    completed = False

    def check():
        window = next(w for w in app.topLevelWindows() if isinstance(w, QQuickWindow))
        bridge = qmlEngine(window).rootContext().contextProperty("bridge")
        bridge.setMotionEnabled(False)
        bridge.setLanguage("en")
        bridge.setMode("chat")
        window.resize(1540, 980)
        window.requestActivate()
        window.navigateTo("forge", False)
        window.setProperty("chatHistoryVisible", False)

        def item(name):
            # Delegates may belong to a component's visual but not QObject tree.
            app.processEvents()
            pending = [window.contentItem()]
            while pending:
                node = pending.pop()
                if node.objectName() == name:
                    return node
                pending.extend(node.childItems())
            raise AssertionError(name)

        def press(name):
            target = item(name)
            assert target.isVisible(), name
            target.forceActiveFocus()
            QTest.keyClick(window, Qt.Key_Space)
            app.processEvents()

        def event(code, **data):
            bridge._accept_event({"kind": "step", "data": {"event": code, **data}})
            app.processEvents()

        panel = item("forgeAgentNetwork")
        assert panel.isVisible() and panel.property("showingConfiguredAgents")
        assert not item("agentNetworkCore").property("active")
        assert not panel.property("animateGraph")
        bridge._running = True
        command = {"kind": "command", "data": {"role": "user"}}
        bridge._accept_event(command)
        event("subagents.spawn", count=7)
        assert panel.property("summary") == "Dispatched: 7"
        assert item("orchestrationParticipants").property("count") == 0

        event("subagent.start", name="reviewer", spawn_index=0)
        event("subagent.finish", name="reviewer", spawn_index=0, ok=False, duration_ms=17)
        for i in range(1, 7):
            event("subagent.start", name=f"worker-{i}", spawn_index=i)
        assert item("orchestrationParticipants").property("count") == 7
        assert item("agentNetworkNode_0").property("stateLabel") == "Error"
        assert not panel.property("animateGraph")  # Reduced motion, even while running.
        assert panel.property("pageCount") > 1
        press("agentNetworkNextPage")
        assert panel.property("graphPage") == 1
        for _ in range(panel.property("pageCount") - 1):
            press("agentNetworkNextPage")
        assert panel.property("graphPage") == 0
        press("agentNetworkNode_0")
        assert item("agentNetworkEvidence").property("text") == "subagent.finish [0] · 17 ms"
        press("agentNetworkShowTrace")
        assert item("agentNetworkFlow").property("count") == 2
        press("agentNetworkShowTrace")
        assert item("agentNetworkFlow").property("count") == 9
        press("agentNetworkTab_graph")

        window.navigateTo("orchestrate", False)
        press("orchestrationParticipant_0")
        assert item("orchestrationTraceName").property("text") == "reviewer"
        assert item("orchestrationEvents").property("count") == 2
        press("orchestrationAllEvents")
        assert item("orchestrationEvents").property("count") == 9
        bridge._running = False
        bridge.stateChanged.emit()
        bridge.setLanguage("ru")
        window.navigateTo("forge", False)
        assert item("agentNetworkNode_1").property("stateLabel") == "Нет итога"
        bridge._accept_event(command)
        event("subagent.start", name="demo-only", simulated=True)
        assert item("orchestrationParticipants").property("count") == 0
        assert not panel.property("selectedAgentId")
        assert panel.property("summary").startswith("Демо")
        assert item("orchestrationRunState").property("text") == "ДЕМО"

    def probe():
        nonlocal completed
        try:
            check()
            completed = True
        except Exception:
            failures.append(traceback.format_exc())
        finally:
            app.quit()

    QTimer.singleShot(100, probe)
    sys.argv = ["gigaforge.desktop", "--offline", "--repo", sys.argv[1], "--view", "settings"]
    try:
        runpy.run_module("gigaforge.desktop", run_name="__main__")
    except SystemExit as exc:
        assert exc.code == 0
    assert completed, "\n".join(failures) or "The desktop closed before the check ran"


if __name__ == "__main__":
    _launch()
