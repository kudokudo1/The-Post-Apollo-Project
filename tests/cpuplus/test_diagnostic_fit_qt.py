#!/usr/bin/env python3
"""Actual diagnostic layout with native Qt pointer; all child execution denied."""
import json, os, tempfile
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QPointF,Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlEngine, QQmlComponent
from PySide6.QtTest import QTest
ROOT=Path(__file__).resolve().parents[2]
app=QGuiApplication([])
with tempfile.TemporaryDirectory() as d:
    t=Path(d);q=t/"Quickshell";q.mkdir()
    (q/"qmldir").write_text("module Quickshell\nScope 1.0 Scope.qml\nsingleton Quickshell 1.0 Quickshell.qml\n")
    (q/"Scope.qml").write_text("import QtQuick\nQtObject{default property list<QtObject> data}")
    (q/"Quickshell.qml").write_text("pragma Singleton\nimport QtQuick\nQtObject{readonly property string dataDir:'';function shellPath(p){return p}}")
    io=q/"Io";io.mkdir()
    (io/"qmldir").write_text("module Quickshell.Io\nProcess 1.0 Process.qml\nStdioCollector 1.0 StdioCollector.qml\nSplitParser 1.0 SplitParser.qml\n")
    # No actual child processes are started, including background scan. Real
    # QML owner and renderer remain intact; actual process continuity is CI.
    (io/"Process.qml").write_text("import QtQuick\nQtObject{property bool running:false;property bool stdinEnabled:false;property var command;property var stdout;property var stderr;signal started();signal exited(int code,int status);function exec(args){throw 'NO LIVE PROCESS'} function write(v){throw 'NO LIVE PROCESS'}}")
    (io/"StdioCollector.qml").write_text("import QtQuick\nQtObject{property string text:'';signal streamFinished()}")
    (io/"SplitParser.qml").write_text("import QtQuick\nQtObject{signal read(string data)}")
    qs=t/"qs";qs.mkdir();sv=qs/"services";sv.mkdir()
    (sv/"diagnostics").symlink_to(ROOT/"services/diagnostics",target_is_directory=True)
    (qs/"components").symlink_to(ROOT/"components",target_is_directory=True)
    (sv/"forest").symlink_to(ROOT/"services/forest",target_is_directory=True)
    mem=sv/"memory";mem.mkdir()
    (mem/"qmldir").write_text("module qs.services.memory\nsingleton MemoryOperation 1.0 MemoryOperation.qml\n")
    (mem/"MemoryOperation.qml").write_text("pragma Singleton\nimport QtQuick\nQtObject{property bool busy:false;property int revision:0;property string feedback:'TEST';function request(a,v){throw 'NO LIVE OPERATION'}}")
    (mem/"MemoryQueueSessionHost.js").symlink_to(ROOT/"services/memory/MemoryQueueSessionHost.js")
    engine=QQmlEngine();engine.addImportPath(d)
    c=QQmlComponent(engine)
    scene="""import QtQuick
import "../../widgets/cpuplus"
import qs.services.diagnostics
Window{
    id:window;width:320;height:620;visible:true
    CpuPlusMemoryActuatorPane{id:pane;anchors.fill:parent;diagnosticSubject:"ALL"}
    function openWorkbench(){pane.setScanMode("STOPPED");pane.selectMenu(4)}
    function selectFour(){let w=find(pane,"cpuplusDiagnosticWorkshop");w.edit("selected",["threads","memory","census","storage"])}
    function find(item,name){if(item.objectName===name)return item;for(const k of item.children){let f=find(k,name);if(f)return f;}return null}
    function fitState(){const v=find(pane,"cpuplusMemoryScroll"), h=find(pane,"cpuplusWorkHeader"), f=find(pane,"cpuplusMemoryFooter"),w=find(pane,"cpuplusDiagnosticWorkshop"),r=find(pane,"cpuplusMemoryScrollRail"), e=find(pane,"cpuplusWorkshopExecute");return JSON.stringify({height:v.height,content:v.contentHeight,y:v.contentY,header:[h.y,h.height],footer:[f.y,f.height],rail:[r.x,r.y,r.width,r.height,r.visible],bodyRight:w.mapToItem(window.contentItem,w.width,0).x,execute:[e.mapToItem(v,0,0).y,e.height],busy:CpuPlusDiagnostics.busy})}
}"""
    c.setData(scene.encode(),QUrl.fromLocalFile(str(ROOT/"tests/cpuplus/DiagnosticFitPortable.qml")))
    assert not c.isError(), [str(e) for e in c.errors()]
    window=c.create();assert window
    QTest.qWait(200);window.openWorkbench();QTest.qWait(200)
    window.selectFour();QTest.qWait(200)
    tall=json.loads(window.fitState())
    assert tall["content"]<=tall["height"]+1 and not tall["rail"][4], tall
    assert not tall["busy"]
    window.resize(320,500);QTest.qWait(150)
    compact=json.loads(window.fitState())
    assert compact["content"]>compact["height"]+1 and compact["rail"][4],compact
    assert compact["bodyRight"]<=compact["rail"][0]-4,compact
    assert compact["rail"][1]>=compact["header"][0]+compact["header"][1] and compact["rail"][1]+compact["rail"][3]<=compact["footer"][0],compact
    def click_track(end):
        x,y,w,h,_=compact["rail"]
        QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,QPointF(x+w/2,y+h-1 if end else y+1).toPoint())
        QTest.qWait(80)
    click_track(True)
    bottom=json.loads(window.fitState())
    assert abs(bottom["y"]-(bottom["content"]-bottom["height"]))<1, bottom
    assert bottom["execute"][0]>=0 and bottom["execute"][0]+bottom["execute"][1]<=bottom["height"]+1,bottom
    assert bottom["header"]==compact["header"] and bottom["footer"]==compact["footer"] and not bottom["busy"],bottom
    click_track(False)
    top=json.loads(window.fitState())
    assert abs(top["y"])<.01 and top["header"]==compact["header"] and top["footer"]==compact["footer"] and not top["busy"],top
    print("CPU_DIAG_FIT_NATIVE_PASS",tall,compact,bottom,top)
