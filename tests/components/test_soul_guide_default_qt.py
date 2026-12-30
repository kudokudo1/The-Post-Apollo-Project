#!/usr/bin/env python3
"""Actual Soul viewport/Navigator/thumbnail/slider, with no AstroTerm process in this local fixture."""
import os,tempfile
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QObject,QPointF,Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickItem,QQuickWindow
from PySide6.QtTest import QTest
ROOT=Path(__file__).resolve().parents[2]
app=QGuiApplication([])
with tempfile.TemporaryDirectory() as t:
    q=Path(t)/"Quickshell";q.mkdir()
    (q/"qmldir").write_text("module Quickshell\nsingleton Quickshell 1.0 Quickshell.qml\n")
    (q/"Quickshell.qml").write_text("pragma Singleton\nimport QtQuick\nQtObject {function shellPath(p){return p}}\n")
    io=q/"Io";io.mkdir()
    (io/"qmldir").write_text("module Quickshell.Io\nProcess 1.0 Process.qml\nStdioCollector 1.0 StdioCollector.qml\n")
    (io/"Process.qml").write_text("import QtQuick\nQtObject{property bool running:false;property var command;property bool stdinEnabled:false;property var stdout;signal started();signal exited(int code);function write(s){throw 'no process'}}\n")
    (io/"StdioCollector.qml").write_text("import QtQuick\nQtObject{property string text:''}\n")
    engine=QQmlApplicationEngine();engine.addImportPath(t)
    engine.load(QUrl.fromLocalFile(str(ROOT/"tests/fixtures/SoulGuideDefaultQt.qml")))
    assert engine.rootObjects()
    win=engine.rootObjects()[0];doc=win.findChild(QObject,"defaultBoardDoc");controls=win.findChild(QObject,"soulPane6ModeOne")
    def find(name):
        obj=win.findChild(QObject,name);assert obj,name;return obj
    def pixels(obj):
        QTest.qWait(150)
        pos=obj.mapToScene(QPointF(0,0)).toPoint()
        shot=win.grabWindow()
        return {shot.pixelColor(pos.x()+x,pos.y()+y).name() for x in range(1,int(obj.width())-1) for y in range(1,int(obj.height())-1)}
    def variant(value):return value.toVariant() if hasattr(value,"toVariant") else value
    for mode in ("random","checker"):
        assert win.newGuide(mode,False);QTest.qWait(200)
        main=win.mainGuide();nav=find("soulNavigatorGuide");thumb=find("defaultThumbnailGuide")
        assert main.property("guideCoverage")==nav.property("guideCoverage")==thumb.property("coverage")==controls.property("guideOpacity")==40
        assert find("soulPane6OpacitySlider").property("value")==40 and find("soulPane6OpacityReadback").property("text")=="40%"
        assert "guideOpacity" not in variant(doc.property("selectedBoard"))
        for g in (main,nav,thumb):
            p=pixels(g);assert len(p)>1 and p!={"#686868"},(mode,g.objectName(),p)
        assert doc.setGuideOpacity(100);QTest.qWait(200)
        assert main.property("guideCoverage")==nav.property("guideCoverage")==thumb.property("coverage")==controls.property("guideOpacity")==100
        assert pixels(main)=={"#686868"}
        snapshot=variant(doc.exportSnapshot(doc.property("selectedId")));assert snapshot["guideOpacity"]==100
        assert win.reopenCurrent("explicit-"+mode,False);QTest.qWait(150)
        assert win.mainGuide().property("guideCoverage")==100 and controls.property("guideOpacity")==100
        legacy=dict(snapshot);legacy.pop("guideOpacity")
        assert win.reopenCurrent("legacy-"+mode,True);QTest.qWait(150)
        assert win.mainGuide().property("guideCoverage")==40 and controls.property("guideOpacity")==40
    assert win.newGuide("random",True);QTest.qWait(150)
    assert win.mainPaper().isVisible() and not win.mainGuide().isVisible()
    assert pixels(win.mainPaper())=={"#ffffff"}
print("PASS: real new Random/Checker viewport, Navigator, layer thumbnail, slider 40%, patterned pixels; explicit100/legacy reopen and unchanged paper")
