"""Actual New Canvas form/board owner repeated creation and cancel.
The in-memory preference adapter is explicit; actual FileView restart is hosted.
"""
import os,tempfile
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QPointF,Qt
from PySide6.QtGui import QGuiApplication,QColor
from PySide6.QtQuick import QQuickWindow,QQuickItem
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtTest import QTest
app=QGuiApplication([]);engine=QQmlApplicationEngine()
with tempfile.TemporaryDirectory() as t:
    q=Path(t)/"Quickshell";q.mkdir()
    (q/"qmldir").write_text("module Quickshell\nsingleton Quickshell 1.0 Quickshell.qml\n")
    (q/"Quickshell.qml").write_text("pragma Singleton\nimport QtQuick\nQtObject {function shellPath(p){return p}}\n")
    io=q/"Io";io.mkdir()
    (io/"qmldir").write_text("module Quickshell.Io\nProcess 1.0 Process.qml\nStdioCollector 1.0 StdioCollector.qml\n")
    (io/"Process.qml").write_text("import QtQuick\nQtObject{property bool running:false;property var command;property bool stdinEnabled:false;property var stdout;signal started();signal exited(int code);onRunningChanged:if(running)throw new Error('Unexpected process');function write(s){throw 'no process'}}\n")
    (io/"StdioCollector.qml").write_text("import QtQuick\nQtObject{property string text:''}\n")
    place=Path(t)/"qs/services/location";place.mkdir(parents=True)
    (place/"qmldir").write_text("module qs.services.location\nsingleton PlaceRegistry 1.0 PlaceRegistry.qml\n")
    (place/"PlaceRegistry.qml").write_text("pragma Singleton\nimport QtQuick\nQtObject{readonly property string storageState:'unavailable';readonly property var effectivePlace:null}\n")
    engine.addImportPath(t)
    engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("soul_new_canvas_defaults_harness.qml").resolve())))
    win=engine.rootObjects()[0];QTest.qWait(250)
    def find(name):
        pending=[win.contentItem()]
        while pending:
            i=pending.pop()
            if i.objectName()==name:return i
            pending.extend(i.childItems())
        raise AssertionError(name)
    def click(name):
        i=find(name);assert i.isVisible(),name
        p=i.mapToScene(QPointF(i.width()/2,i.height()/2)).toPoint()
        QTest.mouseClick(win,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,p);QTest.qWait(100)
    d=find("soulCanvasNewDialog")
    assert d.property("pixelWidth")==120 and d.property("guideOpacity")==40
    def variant(obj):return obj.toVariant() if hasattr(obj,"toVariant") else obj
    before=win.property("boardCount")
    assert d.setDpi(300) and d.applyPreset(1)
    for key,value in dict(unit="cm",colorExpression="CMYK",project=5,paperEnabled=True,paperColor="#123456",guideOpacity=77).items():d.setProperty(key,value)
    find("soulNewSkyGuide").setProperty("mode","fixed")
    find("soulNewSkyGuideLatitude").setProperty("text","40")
    find("soulNewSkyGuideLongitude").setProperty("text","-77")
    find("soulNewSkyGuideUtc").setProperty("text","2026-12-30T00:00:00")
    find("soulNewFileName").setProperty("text","Name not retained")
    assert win.property("boardCount")==before
    click("soulNewOkay")
    assert not win.property("opened") and win.property("boardCount")==before+1
    b=variant(win.property("selectedBoard"));receipt=variant(win.property("confirmed"))
    assert b["width"]==2480 and b["height"]==3508 and b["guideOpacity"]==77 and b["metadata"]["paperColor"]=="#123456"
    assert b["skyGuide"]==receipt["guide"] and receipt["dpi"]==300 and receipt["unit"]=="cm" and "name" not in receipt
    win.setProperty("opened",True);QTest.qWait(150)
    def verify():
        d=find("soulCanvasNewDialog")
        assert (d.property("pixelWidth"),d.property("pixelHeight"),d.property("dpi"),d.property("unit"),d.property("project"),d.property("paperPreset"),d.property("guideOpacity"))==(2480,3508,300,"cm",5,1,77)
        assert d.property("paperColor")=="#123456" and d.property("paperEnabled")
        assert find("soulNewSkyGuide").property("mode")=="fixed" and find("soulNewSkyGuideLongitude").property("text")=="-77"
        assert find("soulNewSkyGuideUtc").property("text")=="2026-12-30T00:00:00"
        assert find("soulNewFileName").property("text")==""
        return d
    d=verify();d.setProperty("pixelWidth",999);d.setProperty("paperColor","#ffffff")
    click("soulNewCancel")
    assert not win.property("opened") and win.property("boardCount")==before+1 and variant(win.property("confirmed"))==receipt
    win.setProperty("opened",True);QTest.qWait(150);verify()
    click("soulNewOkay")
    assert win.property("boardCount")==before+2 and not win.property("opened")
    print("PASS: actual New Canvas form/board owner, remembered successful settings, guide coverage, exact manual observer, Cancel untouched, new name blank; cold FileView separately hosted")
