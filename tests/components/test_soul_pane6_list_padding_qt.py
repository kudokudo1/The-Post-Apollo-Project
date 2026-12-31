"""Actual inline list content padding, clipped mid-scroll and exact bottom."""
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
    assert window.setupLayers(16)
    window.resizePane(180,380);QTest.qWait(250)
    assert window.selectFirst();QTest.qWait(150)
    listview=find("soulPane6List");host=find("soulPane6ListHost");bar=find("soulPane6ListScrollbar")
    assert listview.property("count")==window.property("rowCount")
    n=listview.property("count");spacing=listview.property("spacing")
    origin=listview.property("originY")
    listview.setProperty("contentY",origin);QTest.qWait(180)
    first=find("soulPane6ListItem_1");second=find("soulPane6ListItem_2")
    a=first.mapToItem(listview,QPointF(0,0));b=second.mapToItem(listview,QPointF(0,0))
    print("PAD top",a.y(),"spacing",spacing,"next",b.y()-a.y()-first.height(),flush=True)
    assert abs(a.y()-spacing)<.1 and abs(b.y()-a.y()-first.height()-spacing)<.1
    assert listview.height()==host.height()-2
    end=origin+listview.property("contentHeight")-listview.height()
    assert abs(bar.property("maxContentY")-(end-origin))<.1
    # Exercise the actual shared scrollbar, whose content range includes
    # the inline spacers; unrelated body-wheel routing is unchanged.
    pos=bar.mapToScene(QPointF(bar.width()/2,bar.height()/2)).toPoint()
    QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,pos);QTest.qWait(180)
    assert listview.property("contentY")>origin
    mid=origin+37;listview.setProperty("contentY",mid);QTest.qWait(180)
    # No permanent top inset: a real row crosses the viewport edge.
    rows=[item for item in listview.property("contentItem").childItems() if item.objectName().startswith("soulPane6ListItem_")]
    assert any(item.mapToItem(listview,QPointF(0,0)).y()<0<item.mapToItem(listview,QPointF(0,item.height())).y() for item in rows)
    listview.setProperty("contentY",end);QTest.qWait(180)
    last=find("soulPane6ListItem_"+str(n))
    bottom=last.mapToItem(listview,QPointF(0,last.height())).y()
    print("PAD bottom",listview.height()-bottom,"extent",listview.property("contentHeight"),flush=True)
    assert abs(listview.height()-bottom-spacing)<.1
    assert abs(bar.property("scrollRatio")-1)<.01
    # Scroll and actual visible layer-row pointer remain active.
    selected=window.property("selectedLayerId")
    lastdata=last.property("modelData");lastid=(lastdata.toVariant() if hasattr(lastdata,"toVariant") else lastdata)["id"]
    assert selected!=lastid
    click(find("soulLayerEntry_"+lastid))
    assert window.property("selectedLayerId")==lastid and listview.property("currentIndex")==n-1
    assert listview.height()==host.height()-2
print("SOUL_P6_LIST_PADDING_PASS inline symmetric content gaps, clipping in motion, true scroll range")
