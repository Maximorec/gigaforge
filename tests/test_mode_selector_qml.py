"""Keyboard and responsive contracts for the shared native mode selector."""
from __future__ import annotations

from pathlib import Path

import pytest

_app = None


def test_mode_switch_requires_activation_and_respects_running_state(monkeypatch):
    global _app
    pytest.importorskip("PySide6.QtQuick")
    from PySide6.QtCore import QObject, Qt, QUrl
    from PySide6.QtGui import QAccessible, QGuiApplication
    from PySide6.QtQml import QQmlComponent, QQmlEngine, QQmlPropertyMap
    from PySide6.QtTest import QTest

    monkeypatch.setenv("QT_QPA_PLATFORM", "offscreen")
    _app = QGuiApplication.instance() or QGuiApplication([])
    engine = QQmlEngine()
    bridge = QQmlPropertyMap()
    for name, value in {
        "appearanceTheme": "jubilee", "isLightTheme": False, "density": "compact", "running": False,
    }.items():
        bridge.insert(name, value)
    engine.rootContext().setContextProperty("bridge", bridge)
    directory = Path(__file__).resolve().parents[1] / "gigaforge/desktop/qml"
    source = f"""
import QtQuick
import QtQuick.Controls
import "{directory.as_uri()}" as Components
ApplicationWindow {{
    id: testWindow
    width: 400; height: 220; visible: true
    property int switches: 0
    Components.ModeSelector {{
        objectName: "selector"
        width: 156; height: 34; language: "en"
        onModeSelected: function(value) {{ mode = value; testWindow.switches += 1 }}
    }}
}}
"""
    component = QQmlComponent(engine)
    component.setData(source.encode(), QUrl.fromLocalFile(str(directory / "selector_test.qml")))
    window = component.create()
    assert window is not None, "\n".join(error.toString() for error in component.errors())
    window.requestActivate()
    _app.processEvents()
    try:
        selector = window.findChild(QObject, "selector")
        layout = selector.childItems()[0]
        buttons = {item.objectName(): item for item in layout.childItems() if item.objectName()}
        chat, agent, goal = [buttons["modeSelector_" + name] for name in ("chat", "agent", "goal")]
        assert chat.property("selectedMode") and chat.property("modeLabel") == "Chat"
        accessible_chat = QAccessible.queryAccessibleInterface(chat)
        assert accessible_chat.role() == QAccessible.Role.RadioButton
        assert accessible_chat.state().checked
        assert accessible_chat.text(QAccessible.Text.Name) == "Chat"
        chat.forceActiveFocus(Qt.TabFocusReason)
        assert chat.hasActiveFocus()
        QTest.keyClick(window, Qt.Key_Right, Qt.AltModifier)
        assert chat.hasActiveFocus() and selector.property("mode") == "chat"
        QTest.keyClick(window, Qt.Key_Right)
        assert agent.hasActiveFocus()
        QTest.keyClick(window, Qt.Key_End)
        assert goal.hasActiveFocus() and selector.property("mode") == "chat"
        QTest.keyClick(window, Qt.Key_Return)
        assert window.property("switches") == 1 and selector.property("mode") == "goal"
        assert not accessible_chat.state().checked
        assert QAccessible.queryAccessibleInterface(goal).state().checked
        QTest.keyClick(window, Qt.Key_Return)
        assert window.property("switches") == 1
        QTest.keyClick(window, Qt.Key_Right)
        assert chat.hasActiveFocus()
        QTest.keyClick(window, Qt.Key_Space)
        assert window.property("switches") == 2 and selector.property("mode") == "chat"

        selector.setProperty("width", 140)
        assert selector.property("showLabels") and not selector.property("showIcons")
        selector.setProperty("width", 100)
        assert not selector.property("showLabels") and selector.property("showIcons")
        selector.setProperty("language", "ru")
        assert agent.property("modeLabel") == "Агент"
        assert agent.property("modeDescription")
        bridge.insert("running", True)
        _app.processEvents()
        assert not selector.property("canChangeMode") and not agent.property("enabled")
        QTest.keyClick(window, Qt.Key_Return)
        assert window.property("switches") == 2
    finally:
        window.close()
        window.deleteLater()
        _app.processEvents()
