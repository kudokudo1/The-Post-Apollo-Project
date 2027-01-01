"""Actual Qt timers and shared SystemTelemetry owner; synthetic Process boundary only."""
from pathlib import Path
import os,tempfile
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickWindow
from PySide6.QtTest import QTest
with tempfile.TemporaryDirectory() as temp:
    os.environ["XDG_CONFIG_HOME"]=temp
    q=Path(temp)/"Quickshell";q.mkdir()
    (q/"qmldir").write_text("module Quickshell\nScope 1.0 Scope.qml\nsingleton Quickshell 1.0 Quickshell.qml\n")
    (q/"Scope.qml").write_text("import QtQuick\nItem{}\n")
    (q/"Quickshell.qml").write_text("pragma Singleton\nimport QtQuick\nQtObject{function env(k){return ''}}\n")
    io=q/"Io";io.mkdir()
    (io/"qmldir").write_text("module Quickshell.Io\nProcess 1.0 Process.qml\nStdioCollector 1.0 StdioCollector.qml\n")
    (io/"StdioCollector.qml").write_text("import QtQuick\nQtObject{property string text:'';signal streamFinished()}\n")
    # Actual collector command is never launched. Stream + exit events are
    # delivered asynchronously through the original owner's exact custody path.
    (io/"Process.qml").write_text('''import QtQuick
Item{
    id:p
    property bool running:false
    property var stdout
    property var stderr
    property int attempts:0
    signal exited(int code,int status)
    function exec(argv){
        if(running)throw new Error("overlapping command")
        if(argv[0]!=="/usr/bin/python3"||argv[1]!=="-c")throw new Error("unexpected command")
        attempts++;running=true;settle.restart()
    }
    Timer{
        id:settle;interval:130;repeat:false
        onTriggered:{
            p.stdout.text=JSON.stringify({thermal:[],fans:[],system:[
                {id:"system:cpu",category:"CPU",usage:p.attempts},
                {id:"system:memory",category:"MEMORY",usage:30+p.attempts}],error:""})
            p.stderr.text="";p.stdout.streamFinished();p.stderr.streamFinished()
            p.running=false;p.exited(0,0)
        }
    }
}''')
    app=QGuiApplication([]);app.setOrganizationName("PA-CI");app.setOrganizationDomain("fixture.invalid")
    engine=QQmlApplicationEngine();engine.addImportPath(temp)
    engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("system_shared_cadence_harness.qml").resolve())))
    assert engine.rootObjects();h=engine.rootObjects()[0]
    def count():return h.accounting().toVariant()["attempts"]
    def phase(legacy,both):
        h.setProperty("cpuVisible",False);h.setProperty("appVisible",False);QTest.qWait(250)
        h.setProperty("legacy",legacy)
        start=count(); cpu0=h.property("cpuPublications"); app0=h.property("appPublications")
        h.setProperty("cpuVisible",True);QTest.qWait(950)
        h.setProperty("appVisible",both);QTest.qWait(5650)
        h.setProperty("cpuVisible",False);h.setProperty("appVisible",False);QTest.qWait(250)
        a=count()-start; cp=h.property("cpuPublications")-cpu0; ap=h.property("appPublications")-app0
        assert cp==a and (ap==a if both else ap==0),(legacy,both,a,cp,ap)
        idle=count();QTest.qWait(2000);assert count()==idle,"closed monitors must not poll"
        return a
    old_single=phase(True,False)
    old_both=phase(True,True)
    new_single=phase(False,False)
    new_both=phase(False,True)
    assert old_single==new_single==new_both==3 and old_both>=5,(old_single,old_both,new_single,new_both)
    assert h.property("effectiveInterval")==0
    h.setProperty("favorites",True);assert h.property("effectiveInterval")==10000
    h.setProperty("cpuVisible",True);assert h.property("effectiveInterval")==1900
    h.setProperty("cpuVisible",False);h.setProperty("favorites",False)
    a=count();h.refreshExplicitly();QTest.qWait(250);assert count()==a+1
    print(f"SYSTEM_SHARED_CADENCE_NATIVE_PASS legacy one/both {old_single}/{old_both}; shared one/both {new_single}/{new_both}, zero hidden, 10s favorites, explicit refresh")
