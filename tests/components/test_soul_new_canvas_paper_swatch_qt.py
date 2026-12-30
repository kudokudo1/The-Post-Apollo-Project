"""Native New Canvas paper-color chip, editable hex and compact units."""
import os,tempfile
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QPointF,Qt,QObject
from PySide6.QtGui import QGuiApplication,QColor
from PySide6.QtQuick import QQuickWindow,QQuickItem
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtTest import QTest
app=QGuiApplication([]);engine=QQmlApplicationEngine()
engine.addImportPath(str(Path(__file__).resolve().parents[1]/"fixtures"/"qt-imports"))
# Shared preview now imports its real Astro reader; bare Qt fixture does
# not launch Quickshell or invent observer telemetry. Unavailable process
# boundary only, while all actual paper controls/geometry remain native.
fixture=tempfile.TemporaryDirectory()
q=Path(fixture.name)/"Quickshell";q.mkdir()
(q/"qmldir").write_text("module Quickshell\nsingleton Quickshell 1.0 Quickshell.qml\n")
(q/"Quickshell.qml").write_text("pragma Singleton\nimport QtQuick\nQtObject {function shellPath(p){return p}}\n")
io=q/"Io";io.mkdir()
(io/"qmldir").write_text("module Quickshell.Io\nProcess 1.0 Process.qml\nStdioCollector 1.0 StdioCollector.qml\n")
(io/"Process.qml").write_text("import QtQuick\nQtObject{property bool running:false;property bool stdinEnabled:false;property var command;property var stdout;signal started();signal exited(int code);onRunningChanged:if(running)Qt.callLater(()=>{running=false;exited(1)});function write(s){throw 'unavailable process'}}\n")
(io/"StdioCollector.qml").write_text("import QtQuick\nQtObject{property string text:''}\n")
engine.addImportPath(fixture.name)
engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("soul_new_canvas_paper_swatch_harness.qml").resolve())))
win=engine.rootObjects()[0];QTest.qWait(200)
def find(name,root=None):
    pending=[root if root is not None else win.contentItem()]
    while pending:
        i=pending.pop()
        if i.objectName()==name:return i
        pending.extend(i.childItems())
    raise AssertionError(name)
def click(item):
    p=item.mapToScene(QPointF(item.width()/2,item.height()/2)).toPoint()
    QTest.mouseClick(win,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,p);QTest.qWait(100)
d=find("soulCanvasNewDialog")
names=[f"soulNewProject_{i}" for i in range(1,7)]+["soulNewOkay","soulNewCancel","soulNewSwap","soulNewEqual"]+[f"soulNewSkyGuideMode_{mode}" for mode in ("random","checker","fixed","live")]
for name in names:
    button=find(name)
    assert button.property("bordered") and button.property("borderThickness")==1,name
click(find("soulNewProject_3"));assert find("soulNewProject_3").property("selected") and d.property("project")==3
click(find("soulNewSkyGuideMode_checker"));assert find("soulNewSkyGuideMode_checker").property("selected")
click(find("soulNewSkyGuideMode_random"));assert find("soulNewSkyGuideMode_random").property("selected")
chip=find("soulNewPaperColorChip");preview=find("soulNewPaperColorPreview");label=find("soulNewPaperSwatch")
assert preview.property("color")==QColor("#ffffff") and label.property("labelText")=="#ffffff"
assert chip.property("interactive") and label.property("interactive") and not d.property("paperEnabled")
click(chip);popup=win.findChild(QObject,"soulNewPaperPopup")
assert popup.property("visible")
draftPreview=find("soulNewPaperDraftColorPreview")
click(find("soulNewPaperPreset_4676a7"))
assert draftPreview.property("color")==QColor("#4676a7")
assert d.property("paperColor")=="#ffffff"
click(find("soulNewPaperApply"))
assert d.property("paperColor")=="#4676a7" and preview.property("color")==QColor("#4676a7")
assert label.property("labelText")=="#4676a7" and not d.property("paperEnabled")
click(find("soulNewPaperEnabled"));assert d.property("paperEnabled") and chip.property("interactive")
click(label);hexInput=find("soulNewPaperHex")
click(hexInput);hexInput.remove(0,len(hexInput.property("text")));hexInput.insert(0,"#123456")
QTest.qWait(60)
assert find("soulNewPaperDraftColorPreview").property("color")==QColor("#123456")
assert preview.property("color")==QColor("#4676a7")
click(find("soulNewPaperApply"))
assert d.property("paperColor")=="#123456" and preview.property("color")==QColor("#123456")
assert label.property("labelText")=="#123456"
# The separate visible color patch and hex label cannot cover each other.
for w in (360,220,180):
    win.setProperty("dialogWidth",w);QTest.qWait(80)
    p=preview.mapToScene(QPointF(0,0));q=label.mapToScene(QPointF(0,0))
    assert p.x()+preview.width()<=q.x() and q.x()+label.width()<=d.x()+d.width(),w
    result=preview.grabToImage();QTest.qWait(100);im=result.image()
    assert not im.isNull() and im.pixelColor(im.width()//2,im.height()//2)==QColor("#123456"),w
# Exact unit tokens update without changing pixel dimensions or DPI.
win.setProperty("dialogWidth",360);QTest.qWait(100)
unit=find("soulNewUnit")
for i,value in ((1,"in"),(2,"cm"),(0,"px")):
    click(unit);click(find(f"soulNewUnitOption_{i}"))
    assert unit.property("displayText")==value and d.property("pixelWidth")==120 and d.property("pixelHeight")==120 and d.property("dpi")==96
# Longitude text previously painted directly over its left border. The
# shared observer field now has a separate frame and inset native input.
for w in (360,220,180):
    win.setProperty("dialogWidth",w);QTest.qWait(80)
    for mode in ("fixed","live"):
        click(find("soulNewSkyGuideMode_"+mode))
        frame=find("soulNewSkyGuideLongitudeFrame");field=find("soulNewSkyGuideLongitude")
        assert frame.isVisible() and field.isVisible() and field.mapToItem(frame,QPointF(0,0)).x()==3
        assert field.width()>0
        click(field);field.remove(0,len(field.property("text")));field.insert(0,"-77.1");QTest.qWait(60)
        assert field.property("text")=="-77.1"
        grab=frame.grabToImage();QTest.qWait(100);im=grab.image()
        # Whole uninterrupted left and top edges of the actual frame.
        edge=im.pixelColor(0,0)
        assert edge.alpha()==255 and edge!=QColor("#000000")
        assert all(im.pixelColor(0,y)==edge for y in range(im.height())),(w,mode)
        assert all(im.pixelColor(x,0)==edge for x in range(im.width())),(w,mode)
print("PASS: actual paper preset pointer, draft/live chip pixels, nonoverlap 180–360px, exact px/in/cm display and unchanged dimensions")
