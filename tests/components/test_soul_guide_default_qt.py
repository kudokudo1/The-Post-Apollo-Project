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
    engine.addImportPath(str(Path(__file__).resolve().parents[1]/"fixtures"/"qt-imports"))
    engine.load(QUrl.fromLocalFile(str(ROOT/"tests/fixtures/SoulGuideDefaultQt.qml")))
    assert engine.rootObjects()
    win=engine.rootObjects()[0];doc=win.findChild(QObject,"defaultBoardDoc");controls=win.findChild(QObject,"soulPane6ModeOne")
    def find(name):
        pending=[win.contentItem()]
        while pending:
            obj=pending.pop()
            if obj.objectName()==name:return obj
            pending.extend(obj.childItems())
        raise AssertionError(name)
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
        assert find("soulPane6OpacitySlider").property("currentValue")==100 and find("soulPane6OpacityReadback").property("text")=="100%"
        assert find("soulSkyGuideDensity").property("currentValue")==40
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
    # The new shared STEP instrument must preserve actual guide endpoints and
    # the thin handle's full logical hit area, owner isolation and compact fit.
    def click(obj,x=None):
        p=obj.mapToScene(QPointF(obj.width()/2 if x is None else x,obj.height()/2)).toPoint()
        QTest.mouseClick(win,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,p)
        QTest.qWait(60)
    for width in (100,245):
        controls.setWidth(width)
        for mode in ("random","checker","fixed","live"):
            assert doc.setSkyGuide(mode,0,0,"2026-11-23T12:00:00","manual"),mode
            QTest.qWait(100)
            slider=find("soulPane6OpacitySlider");track=find("soulPane6OpacityGuideTrack")
            thumb=slider.findChild(QObject,"selectorHorizontalThumb")
            assert slider.property("nativeHorizontalStep") and slider.property("horizontalHandlePaintWidthScale")==.45
            assert thumb and track.isVisible() and track.width()>0
            result=track.grabToImage();QTest.qWait(100);im=result.image()
            assert not im.isNull()
            assert all(im.pixelColor(im.width()-1,y).getRgb()==(104,104,104,255) for y in range(im.height())),mode
            assert any(im.pixelColor(0,y).getRgb()!=(104,104,104,255) for y in range(im.height())),mode
            # Actual active-canvas guide density owner is separate from P6
            # layer opacity; both physical endpoints remain usable.
            prior_ink=controls.property("currentOpacity");density=find("soulSkyGuideDensity")
            click(density,1);assert controls.property("guideOpacity")==0 and controls.property("currentOpacity")==prior_ink,mode
            click(density,density.width()-2);assert controls.property("guideOpacity")==100,(mode,density.width(),controls.property("guideOpacity"))
            click(density,density.width()/2);assert 0<controls.property("guideOpacity")<100,mode
            prior_guide=controls.property("guideOpacity")
            click(slider,1);assert controls.property("currentOpacity")==0 and controls.property("guideOpacity")==prior_guide,mode
            click(slider,slider.width()-1);assert controls.property("currentOpacity")==100 and controls.property("guideOpacity")==prior_guide,mode
            click(slider,slider.width()/2);assert 0<controls.property("currentOpacity")<100,mode
            prior=controls.property("currentOpacity")
            click(find("soulPane6OpacityArrow_up"));assert controls.property("currentOpacity")==prior+1
            click(find("soulPane6OpacityArrow_down"));assert controls.property("currentOpacity")==prior
            assert find("soulPane6OpacityReadback").property("text")==str(prior)+"%" and controls.property("guideOpacity")==prior_guide
    # Folder context routes to the real folder owner, not guide coverage.
    oldGuide=controls.property("guideOpacity")
    assert doc.createFolderForSelectedLayer() and doc.selectFolder("folder-1")
    QTest.qWait(100)
    slider=find("soulPane6OpacitySlider")
    assert slider.property("currentValue")==100
    click(slider,slider.width()/2)
    folder=variant(doc.selectedFolder(doc.property("selectedBoard")))
    assert 0<folder["opacity"]<100 and controls.property("guideOpacity")==oldGuide
    assert doc.setFolderLocked("folder-1",True)
    QTest.qWait(100);assert not slider.property("enabledSlider")
    click(slider,1)
    assert variant(doc.selectedFolder(doc.property("selectedBoard")))["opacity"]==folder["opacity"]
    assert win.newGuide("random",True);QTest.qWait(150)
    assert win.mainPaper().isVisible() and not win.mainGuide().isVisible()
    assert pixels(win.mainPaper())=={"#ffffff"}
print("PASS: real new Random/Checker viewport, Navigator, layer thumbnail, independent guide 40%/layer 100% and physical sliders, patterned pixels; explicit100/legacy reopen and unchanged paper")
