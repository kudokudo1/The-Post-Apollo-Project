"""Actual indivisible three-choice P6 row at responsive rail widths."""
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
    engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("soul_pane6_choice_row_harness.qml").resolve())))
    assert engine.rootObjects();window=engine.rootObjects()[0];QTest.qWait(250)
    def find(name):
        items=[window.contentItem()]
        while items:
            i=items.pop()
            if i.objectName()==name:return i
            items.extend(i.childItems())
        raise AssertionError(name)




    from PySide6.QtCore import QPoint,QPointF
    from PySide6.QtGui import QWheelEvent
    def click(item):
        assert item.isVisible() and item.isEnabled(),item.objectName()
        p=item.mapToScene(QPointF(item.width()/2,item.height()/2)).toPoint()
        assert 0<=p.x()<window.width() and 0<=p.y()<window.height(),p
        QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,p);QTest.qWait(120)
    def choose(n,value):
        combo=find("soulPane6Choice_"+str(n));click(combo)
        opt=window.choicePopupOption(n,value);assert opt is not None,(n,value)
        click(opt)
        assert window.property("choices").toVariant()[n-1]==value
    def geometry(w,h=690):
        window.resizePane(w,h);QTest.qWait(180)
        row=find("soulPane6ChoiceSingleRow");group=find("soulPane6ChoiceGroup");scroll=find("soulPane6ChoiceHorizontalViewport");vertical=find("soulPane6LowerViewport")
        fields=[find("soulPane6Choice_"+str(i)) for i in (3,4,5)]
        y=[i.y() for i in fields];assert max(y)-min(y)<.01,(w,y)
        assert all(fields[i+1].x()>=fields[i].x()+fields[i].width()-0.1 for i in range(2))
        assert all(i.width()>=24 for i in fields),(w,[i.width() for i in fields])
        assert group.width()<=vertical.width()+.1 and row.width()==scroll.property("contentWidth")
        # Reveal the complete group in the existing vertical scroll, never
        # individual orphaned choices.
        cy=max(0,min(group.y(),vertical.property("contentHeight")-vertical.height()))
        vertical.setProperty("contentY",cy);QTest.qWait(120)
        assert all(i.isVisible() for i in fields),(w,group.y(),vertical.height(),cy)
        return group,scroll,fields
    group,scroll,fields=geometry(240)
    assert group.x()>0 and not group.property("overflow")
    choose(3,2);choose(4,3);choose(5,2)
    for width in (193,190,160,110,80):
        group,scroll,fields=geometry(width)
        assert group.x()==0 and not group.property("overflow"),(width,group.x(),group.width())
    choose(5,3)
    group,scroll,fields=geometry(48)
    assert group.x()==0 and group.property("overflow") and scroll.property("contentWidth")>scroll.width()
    p=scroll.mapToScene(QPointF(scroll.width()/2,scroll.height()/2))
    for _ in range(4):
        QCoreApplication.sendEvent(window,QWheelEvent(p,p,QPoint(0,0),QPoint(0,-120),Qt.NoButton,Qt.ShiftModifier,Qt.ScrollPhase.NoScrollPhase,False));QTest.qWait(60)
    assert abs(scroll.property("contentX")-(scroll.property("contentWidth")-scroll.width()))<1
    choose(5,1)
    assert window.property("choices").toVariant()[2:5]==[2,3,1]
print("SOUL_PANE6_CHOICE_ROW_NATIVE_PASS all three choices together; side/below/compact horizontal scroll, independent actual popup actions")
