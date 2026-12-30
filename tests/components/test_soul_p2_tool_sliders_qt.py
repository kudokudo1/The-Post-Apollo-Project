"""Actual P2 mode split, shared tool state and pointer edits."""
import os,tempfile
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QPointF,QEvent,Qt,QCoreApplication
from PySide6.QtGui import QGuiApplication,QMouseEvent
from PySide6.QtQuick import QQuickWindow
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtTest import QTest
app=QGuiApplication([]);engine=QQmlApplicationEngine()
with tempfile.TemporaryDirectory() as d:
    # Bare-Qt test does not mount a real Quickshell native process helper.
    # The actual non-astronomical artwork view is used; fail if the unused
    # sky process is somehow started.
    q=Path(d)/"Quickshell";q.mkdir();(q/"qmldir").write_text("module Quickshell\nsingleton Quickshell 1.0 Quickshell.qml\n")
    (q/"Quickshell.qml").write_text("pragma Singleton\nimport QtQuick\nQtObject {function shellPath(p){return p;}}\n")
    io=q/"Io";io.mkdir();(io/"qmldir").write_text("module Quickshell.Io\nProcess 1.0 Process.qml\nStdioCollector 1.0 StdioCollector.qml\n")
    (io/"Process.qml").write_text('''import QtQuick
QtObject{
 property bool running:false;property bool stdinEnabled:false;property var command;property var stdout
 signal started();signal exited(int code)
 onRunningChanged:if(running)throw new Error("Unexpected sky subprocess")
 function write(v){throw new Error("Unexpected sky write")}
}''')
    (io/"StdioCollector.qml").write_text("import QtQuick\nQtObject {property string text: \"\"}\n")
    engine.addImportPath(d)
    engine.addImportPath(str(Path(__file__).resolve().parents[1]/"fixtures"/"qt-imports"))
    engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("soul_lasso_shift_harness.qml").resolve())))
    assert engine.rootObjects()
    window=engine.rootObjects()[0];QTest.qWait(400)
    def find(name):
        queue=[window.contentItem()]
        while queue:
            i=queue.pop()
            if i.objectName()==name:return i
            queue.extend(i.childItems())
        raise AssertionError(name)
    work=find("soulWorkspace");draft=work.property("draft");doc=work.property("artboardDraft")
    assert draft.setExtent("left-outer",100) and draft.setExtent("left-inner",180)
    assert draft.setPaneExtent(2,400)
    QTest.qWait(100)
    def click(name,x=None):
        obj=find(name);assert obj.isVisible(),name
        p=obj.mapToScene(QPointF(obj.width()/2 if x is None else x,obj.height()/2)).toPoint()
        QTest.mouseClick(window,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,p)
        QTest.qWait(80)
    def mode(n):
        click(f"soulPane2Mode_{n}")
        assert draft.paneMode(2)==n
    def visible(name):
        try:return find(name).isVisible()
        except AssertionError:return False
    def tool(s,i):
        click(f"soulPaneOneSection_{s}_button_{i}")
    tool(4,2);assert draft.property("figureMode")=="line"
    assert draft.setFigureMode("polygon")
    QTest.qWait(100)
    assert visible("soulFigureMode") and not visible("soulFigureSides")
    mode(2)
    assert visible("soulFigureSides") and visible("soulToolGroupThickness") and visible("soulToolGroupOpacity")
    assert not visible("soulFigureMode") and not visible("soulFigureFill")
    click("soulFigureSides",find("soulFigureSides").width()-4)
    assert draft.property("figureSides")>10
    sides=draft.property("figureSides")
    mode(1);assert visible("soulFigureMode") and not visible("soulFigureSides") and draft.property("figureSides")==sides
    mode(2);tool(3,2)
    assert draft.paneMode(2)==2 and visible("soulWandTolerance") and not visible("soulRegionContiguous") and not visible("soulRegionOperation")
    click("soulWandTolerance",find("soulWandTolerance").width()-4)
    assert doc.property("wandTolerance")==255
    mode(1);assert visible("soulRegionContiguous") and not visible("soulWandTolerance")
    tool(2,2);mode(2)
    click("soulToolGroupThickness",find("soulToolGroupThickness").width()-4)
    assert draft.property("activeStroke").toVariant()["thickness"]==200
    tool(4,3)
    assert draft.paneMode(2)==2 and visible("soulTextField_size") and visible("soulTextField_opacity") and not visible("soulTextContentEditor")
    click("soulTextField_size",find("soulTextField_size").width()-4)
    assert find("soulTextField_size").property("currentValue")==200
    mode(1);assert visible("soulTextContentEditor") and not visible("soulTextField_size")
    click("soulTextContentEditor")
    for key in (Qt.Key.Key_H,Qt.Key.Key_E,Qt.Key.Key_L,Qt.Key.Key_L,Qt.Key.Key_O):QTest.keyClick(window,key)
    QTest.qWait(60)
    assert find("soulTextContentEditor").property("text")=="hello"
    mode(2);assert not visible("soulTextContentEditor") and not find("soulTextContentEditor").hasActiveFocus()
    mode(1);assert find("soulTextContentEditor").property("text")=="hello"
    tool(2,6)
    assert visible("soulStampShape") and visible("soulStampFollowPath") and not visible("soulStamp_stampDensity")
    mode(2)
    assert all(visible("soulStamp_"+field) for field in ["stampSpacing","stampDensity","stampScatter","stampRotation","stampJitter"])
    assert not visible("soulStampShape") and not visible("soulStampFollowPath")
    click("soulStamp_stampDensity",find("soulStamp_stampDensity").width()-4)
    assert draft.property("stampDensity")==4
    tool(2,7)
    assert draft.paneMode(2)==2 and visible("soulToolGroupThickness") and visible("soulToolGroupOpacity")
    click("soulToolGroupOpacity",find("soulToolGroupOpacity").width()/2)
    assert 0<draft.property("activeStroke").toVariant()["opacity"]<100
    mode(1);assert not visible("soulToolGroupOpacity")
    # Real selection and captured artwork sample, not a dummy transform model.
    assert doc.beginLasso(90,90,False)
    for x,y in [(110,90),(110,110),(90,110)]:assert doc.appendLasso(x,y)
    assert doc.finishLasso() and window.fillSelection(100,100)
    view=find("soulWorkspaceViewport")
    assert view.scaleRotateSelection()
    for _ in range(30):
        QTest.qWait(50)
        if doc.property("transformActive"):break
    assert doc.property("transformActive"),doc.property("notice")
    assert visible("soulTransformApply") and not visible("soulTransform_sx")
    mode(2);assert visible("soulTransform_sx") and visible("soulTransform_angle") and not visible("soulTransformApply")
    sx=find("soulTransform_sx")
    click("soulTransform_sx",sx.width()/2)
    assert sx.property("currentValue")>100
    mode(1);assert visible("soulTransformCancel") and not visible("soulTransform_sx")
    click("soulTransformCancel");assert not doc.property("transformActive")
    print("PASS: actual P2 Tool Group/Sliders split for Figure, Wand, Pencil, Text, Stamp, Blend, Transform; native pointer and same draft values, no duplicate visible controls")
