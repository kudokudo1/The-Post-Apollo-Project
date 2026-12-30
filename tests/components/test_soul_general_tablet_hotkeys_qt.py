"""General Settings and dedicated pen button mapping use separate real owners."""
import os,tempfile,json
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QEvent,Qt,QCoreApplication
from PySide6.QtGui import QGuiApplication,QKeyEvent
from PySide6.QtQuick import QQuickWindow
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtTest import QTest
app=QGuiApplication([]);engine=QQmlApplicationEngine()
with tempfile.TemporaryDirectory() as d:
    # Bare Qt only lacks the unused Quickshell external process boundary.
    # No renderer, document, keyboard or TextInput replacement.
    q=Path(d)/"Quickshell";q.mkdir();(q/"qmldir").write_text("module Quickshell\nsingleton Quickshell 1.0 Quickshell.qml\n")
    (q/"Quickshell.qml").write_text("pragma Singleton\nimport QtQuick\nQtObject {function shellPath(p){return p}}\n")
    io=q/"Io";io.mkdir();(io/"qmldir").write_text("module Quickshell.Io\nProcess 1.0 Process.qml\nStdioCollector 1.0 StdioCollector.qml\n")
    (io/"Process.qml").write_text("import QtQuick\nQtObject{property bool running:false;property bool stdinEnabled:false;property var command;property var stdout;signal started();signal exited(int code);onRunningChanged:if(running)throw 'unexpected process';function write(v){throw 'unexpected write'}}\n")
    (io/"StdioCollector.qml").write_text("import QtQuick\nQtObject{property string text:''}\n")
    # CPU location service is not exercised; keep it explicitly unavailable.
    location=Path(d)/"qs"/"services"/"location";location.mkdir(parents=True)
    (location/"qmldir").write_text("module qs.services.location\nsingleton PlaceRegistry 1.0 PlaceRegistry.qml\n")
    (location/"PlaceRegistry.qml").write_text("pragma Singleton\nimport QtQuick\nQtObject{readonly property string storageState:'unavailable';readonly property var effectivePlace:null}\n")
    engine.addImportPath(d)
    engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("soul_general_tablet_hotkeys_harness.qml").resolve())))
    assert engine.rootObjects();window=engine.rootObjects()[0];QTest.qWait(250)
    def find(name):
        items=[window.contentItem()]
        while items:
            i=items.pop()
            if i.objectName()==name:return i
            items.extend(i.childItems())
        raise AssertionError(name)




    from PySide6.QtCore import QPointF
    def click(name):
        i=find(name);p=i.mapToScene(QPointF(i.width()/2,i.height()/2)).toPoint()
        assert 0<=p.x()<window.width() and 0<=p.y()<window.height(),(name,p)
        QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,p);QTest.qWait(130)
    def state():return json.loads(window.bindings())
    click("soulRailTool_settings")
    click("soulSettingsHotkeysMode")
    assert find("soulHotkeysPage").isVisible() and not find("soulLayoutEditorViewport").isVisible()
    click("soulHotkeyCapture_pencil")
    QTest.keyClick(window,Qt.Key_N);QTest.qWait(120)
    assert state()["row"]=="N" and state()["pen"]=="none"
    click("soulRailTool_pen")
    assert find("soulPenPanel").isVisible()
    click("soulPenHotkeys")
    assert find("soulTabletHotkeysPage").isVisible() and state()["observation"] is None
    try: general=find("soulHotkeysPage")
    except AssertionError: general=None
    assert general is None or not general.isVisible()
    click("soulPenButton_right")
    assert state()["pen"]=="undo" and state()["row"]=="N"
    click("soulPenClose")
    click("soulRailTool_settings");click("soulSettingsHotkeysMode")
    assert state()["row"]=="N"
    click("soulHotkeyReset_pencil");assert state()["row"]=="P" and state()["pen"]=="undo"
    print("SOUL_GENERAL_TABLET_HOTKEYS_NATIVE_PASS Settings real shared catalog, separate stylus mappings, no fabricated observation, independent reset")
