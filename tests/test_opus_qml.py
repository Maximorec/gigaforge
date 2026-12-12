"""Optional Qt smoke-test; no provider required."""
from pathlib import Path
import os
import pytest
_APP=None

def test_opus_component_load():
    global _APP
    pytest.importorskip('PySide6')
    os.environ.setdefault('QT_QPA_PLATFORM','offscreen')
    os.environ.setdefault('QT_QUICK_CONTROLS_STYLE','Basic')
    from PySide6.QtCore import QUrl,QObject
    from PySide6.QtGui import QGuiApplication
    from PySide6.QtQml import QQmlEngine,QQmlComponent,QQmlPropertyMap
    _APP=QGuiApplication.instance() or QGuiApplication([])
    engine=QQmlEngine();bridge=QQmlPropertyMap()
    for key,value in {'appearanceTheme':'jubilee','isLightTheme':False,'density':'compact','running':False,'openPath':''}.items():bridge.insert(key,value)
    engine.rootContext().setContextProperty('bridge',bridge)
    directory=Path(__file__).parents[1]/'gigaforge/desktop/qml'
    source=f'''import QtQuick
import QtQuick.Controls
import "{directory.as_uri()}" as Components
ApplicationWindow {{ width:1024; height:740; visible:true; property string lang:"ru"; Components.OpusDock {{ objectName:"opus"; host:parent }} }}'''
    # Use a window id rather than visual parent, as Popup is not an Item.
    source=source.replace('ApplicationWindow { width:', 'ApplicationWindow { id:win; width:').replace('host:parent','host:win')
    component=QQmlComponent(engine);component.setData(source.encode(),QUrl.fromLocalFile(str(directory/'opus_smoke.qml')))
    window=component.create();assert window is not None,'\n'.join(e.toString() for e in component.errors())
    dock=window.findChild(QObject,'opus');assert dock is not None
    dock.setProperty('visible',True);_APP.processEvents();assert dock.property('visible')
    dock.setProperty('visible',False);window.deleteLater();_APP.processEvents()


def test_opus_wiring_and_shortcuts_static():
    import re
    from collections import Counter
    desktop=Path(__file__).parents[1]/'gigaforge/desktop'
    main=(desktop/'qml/Main.qml').read_text();dock=(desktop/'qml/OpusDock.qml').read_text();bridge=(desktop/'qml_bridge.py').read_text();synapse=(desktop/'qml/SynapseDock.qml').read_text()
    assert 'OpusDock { id: opusDock; host: window }' in main
    assert '|| opusDock.visible' in main and 'opusDock.close()' in main
    assert 'command === "opusBoard"' in main and 'id: "opusBoard"' in main
    assert 'host.openOpus()' in synapse and 'host.stageOpusDraft' in dock
    for slot in ('opusList','opusApply','opusCompare','opusPrepare','opusSaveWorkflow'):
        assert re.search(r'def '+slot+r'\(',bridge) and 'bridge.'+slot+'(' in dock
    counts=Counter(re.findall(r'sequence:\s*"([^"]+)"',main))
    assert all(v==1 for v in counts.values())
    assert counts['Ctrl+Shift+O']==counts['Ctrl+Shift+J']==counts['Ctrl+Shift+T']==1
