"""Native private paper wheel, RGB fields and durable recent-color draft."""
import os,tempfile
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QPointF,Qt,QCoreApplication,QEvent
from PySide6.QtGui import QGuiApplication,QColor,QKeyEvent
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
    d=find("soulCanvasNewDialog");before=win.property("boardCount");ink=win.inkSnapshot()
    def history():return d.property("paperHistory").toVariant()
    def confirmed():return win.property("confirmed").toVariant()["paperHistory"]
    def open_picker():
        click("soulNewPaperColorChip")
        return find("soulNewPaperWheel")
    def type_hex(value):
        click("soulNewPaperHex");i=find("soulNewPaperHex")
        QTest.keyClick(win,Qt.Key_A,Qt.ControlModifier)
        for c in value:QCoreApplication.sendEvent(win,QKeyEvent(QEvent.KeyPress,ord(c.upper()),Qt.NoModifier,c))
        QTest.qWait(80)
        assert i.property("text").lower()==value.lower(),i.property("text")
    def edit_rgb(k,value):
        click("soulNewPaperRgbBox_"+k);i=find("soulNewPaperRgbInput_"+k)
        assert i.hasActiveFocus()
        for c in str(value):QTest.keyClick(win,Qt.Key(ord(c)))
        QTest.keyClick(win,Qt.Key_Return);QTest.qWait(80)
    assert history()==[] and confirmed()==[]
    for shape in ("square","circle","triangle","star"):
        assert win.chooseShape(shape)
        wheel=open_picker();assert wheel.property("draft").property("pickerShape")==shape
        old=d.property("paperColor")
        point=wheel.mapToScene(QPointF(wheel.property("centerX")+wheel.property("fieldRadius")*.25,wheel.property("centerY"))).toPoint()
        QTest.mouseClick(win,Qt.LeftButton,Qt.NoModifier,point);QTest.qWait(80)
        assert d.property("paperColor")==old and history()==[]
        assert find("soulNewPaperDraftColorPreview").property("color")!=QColor(old)
        click("soulNewPaperCancel")
    assert win.inkSnapshot()==ink
    win.resize(220,820);QTest.qWait(100)
    wheel=open_picker();assert wheel.width()<=220
    boxes=[find("soulNewPaperRgbBox_"+k) for k in ("r","g","b")]
    assert all(box.width()>=18 for box in boxes) and len({box.y() for box in boxes})==1
    click("soulNewPaperCancel");win.resize(620,820);QTest.qWait(100)
    open_picker();type_hex("#123456");edit_rgb("g",200)
    assert find("soulNewPaperHex").property("text").lower()=="#12c856"
    assert d.property("paperColor")=="#ffffff" and history()==[] and confirmed()==[]
    click("soulNewPaperApply")
    assert history()==["#12c856"] and d.property("paperColor")=="#12c856" and confirmed()==[]
    colors=["#01010"+str(i) for i in range(1,9)]
    for c in colors:
        open_picker();type_hex(c);click("soulNewPaperApply")
    assert history()==list(reversed(colors[-7:])) and confirmed()==[]
    open_picker();click("soulNewPaperRecent_3");click("soulNewPaperApply")
    expected=[colors[-4]]+[c for c in reversed(colors[-7:]) if c!=colors[-4]]
    assert history()==expected
    open_picker();type_hex("#fedcba");click("soulNewPaperCancel")
    assert history()==expected and d.property("paperColor")==expected[0]
    assert win.inkSnapshot()==ink and win.property("boardCount")==before
    click("soulNewPaperEnabled");click("soulNewOkay")
    assert win.property("selectedBoard").toVariant()["metadata"]["paperColor"]==expected[0]
    assert confirmed()==expected
    win.setProperty("opened",True);QTest.qWait(220);d=find("soulCanvasNewDialog")
    assert history()==expected and d.property("paperColor")==expected[0]
    open_picker();type_hex("#aabbcc");click("soulNewPaperApply")
    assert history()[0]=="#aabbcc" and confirmed()==expected
    click("soulNewCancel")
    assert confirmed()==expected and win.property("boardCount")==before+1
    print("SOUL_PAPER_COLOR_NATIVE_PASS actual shared shape pointer, private RGB ink, seven genuine recent commits, create/reopen/cancel")
