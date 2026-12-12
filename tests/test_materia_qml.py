"""Optional native smoke test; the browser fixture does not replace Qt."""
from pathlib import Path
import os
import pytest

_APP = None
QML_DIR = Path(__file__).parents[1] / 'gigaforge' / 'desktop' / 'qml'


def test_native_material_opt_in_and_explicit_surface():
    global _APP
    pytest.importorskip('PySide6')
    from PySide6.QtCore import QUrl
    from PySide6.QtGui import QGuiApplication
    from PySide6.QtQml import QQmlEngine, QQmlComponent, QQmlPropertyMap
    os.environ.setdefault('QT_QPA_PLATFORM', 'offscreen')
    _APP = QGuiApplication.instance() or QGuiApplication([])
    engine = QQmlEngine()
    bridge = QQmlPropertyMap()
    for key, val in {'appearanceTheme':'jubilee','isLightTheme':False,'density':'compact','motionEnabled':False}.items():
        bridge.insert(key,val)
    engine.rootContext().setContextProperty('bridge',bridge)
    source = f'''import QtQuick
import QtQuick.Window
import "{QML_DIR.as_uri()}" as Components
Window {{
    width: 640; height: 480; visible: false
    property bool materialDesign: true
    property bool aureaComposition: true
    property bool smartComposition: true
    property bool sculptedAnatomy: true
    property string compositionFocus: "chat"
    property var jubileeVisualSettings: ({{motion:false}})
    Components.GlassCard {{ objectName: "reading"; width: 240; height: 100; compositionRole: "chat"; glass: true }}
    Components.GlassCard {{ objectName: "terminal"; y: 120; width: 240; height: 100; materialRole: "files"; surface: "#030B14" }}
    Components.GlassCard {{ objectName: "navigation"; y: 240; width: 240; height: 100; materialRole: "navigation"; dark: true }}
}}'''
    component=QQmlComponent(engine)
    component.setData(source.encode(),QUrl.fromLocalFile(str(QML_DIR/'materia_test.qml')))
    window=component.create()
    assert window is not None, '\n'.join(e.toString() for e in component.errors())
    from PySide6.QtCore import QObject
    _APP.processEvents()
    reading=window.findChild(QObject,'reading');terminal=window.findChild(QObject,'terminal');nav=window.findChild(QObject,'navigation')
    assert reading.property('materia') is True
    assert terminal.property('materia') is False
    assert nav.property('materia') is True
    window.setProperty('materialDesign',False)
    _APP.processEvents()
    assert reading.property('materia') is False
    assert nav.property('materia') is False
    window.deleteLater();_APP.processEvents()
