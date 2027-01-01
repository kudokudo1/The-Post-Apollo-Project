#!/usr/bin/env python3
"""Real CPU++ system, storage, RAM and swap fills; no external process or host write."""
import os,tempfile
from pathlib import Path
os.environ.setdefault('QT_QPA_PLATFORM','offscreen');os.environ.setdefault('QT_QUICK_BACKEND','software')
from PySide6.QtCore import QObject,QPointF,Qt,QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlEngine,QQmlComponent
from PySide6.QtQuick import QQuickItem
from PySide6.QtTest import QTest
ROOT=Path(__file__).resolve().parents[2];app=QGuiApplication([])
with tempfile.TemporaryDirectory() as d:
    t=Path(d);q=t/'Quickshell';q.mkdir()
    (q/'qmldir').write_text('module Quickshell\nScope 1.0 Scope.qml\nsingleton Quickshell 1.0 Quickshell.qml\n')
    (q/'Scope.qml').write_text('import QtQuick\nQtObject{default property list<QtObject> data}')
    (q/'Quickshell.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject{readonly property string dataDir:"";function shellPath(p){return p}}')
    io=q/'Io';io.mkdir();(io/'qmldir').write_text('module Quickshell.Io\nProcess 1.0 Process.qml\nStdioCollector 1.0 StdioCollector.qml\nSplitParser 1.0 SplitParser.qml\n')
    # Native observation QML still mounts its normal process boundary, but no
    # external process can execute. Synthetic samples are injected below.
    (io/'Process.qml').write_text('import QtQuick\nQtObject{property bool running:false;property bool stdinEnabled:false;property var command;property var stdout;property var stderr;signal started();signal exited(int code,int status);function exec(args){throw "NO LIVE PROCESS"} function write(v){throw "NO LIVE PROCESS"}}')
    (io/'StdioCollector.qml').write_text('import QtQuick\nQtObject{property string text:"";signal streamFinished()}')
    (io/'SplitParser.qml').write_text('import QtQuick\nQtObject{signal read(string data)}')
    qs=t/'qs';qs.mkdir();sv=qs/'services';sv.mkdir()
    (sv/'diagnostics').symlink_to(ROOT/'services/diagnostics',target_is_directory=True)
    (qs/'components').symlink_to(ROOT/'components',target_is_directory=True)
    (sv/'forest').symlink_to(ROOT/'services/forest',target_is_directory=True)
    mem=sv/'memory';mem.mkdir()
    (mem/'qmldir').write_text('module qs.services.memory\nsingleton MemoryOperation 1.0 MemoryOperation.qml\n')
    (mem/'MemoryOperation.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject{property bool busy:false;property int revision:0;property string feedback:"TEST";function request(a,v){throw "NO LIVE OPERATION"}}')
    (mem/'MemoryQueueSessionHost.js').symlink_to(ROOT/'services/memory/MemoryQueueSessionHost.js')
    storage=sv/'storage';storage.mkdir();(storage/'qmldir').write_text('module qs.services.storage\nsingleton StorageReclaim 1.0 StorageReclaim.qml\n')
    (storage/'StorageReclaim.qml').write_text('''pragma Singleton
import QtQuick
QtObject{property bool ready:true;property bool checked:true;property bool busy:false;property bool waiting:false
property string armedKey:"";property string targetKey:"";property string feedback:"";property string capacityOutcome:"";property int calls:0
function bytes(n){return n+" B"}function key(v){return v?.state==="available"?v.id+":"+v.mountId+":"+v.mount:""}
function disarm(){armedKey=""}function checkHost(){}function press(v){calls++}}
''')
    scene='''import QtQuick
import QtQuick.Window
import qs.services.storage
import "'''+(ROOT/'widgets/cpuplus').as_uri()+'''" as CPU
import "'''+(ROOT/'widgets/appcontrol').as_uri()+'''" as Monitor
import "'''+(ROOT/'components').as_uri()+'''" as Shared
Window {
 id:w;width:900;height:650;visible:true;color:"#16051F"
 property bool storageOpen:true;property bool memoryOpen:true;property bool monitorOpen:true
 property var v1:({id:"a",mount:"/var",mountId:71,devices:["nvme0n1"],state:"available",usedBytes:40,allocatedBytes:100,unallocatedBytes:500,physicalTotalBytes:1000})
 property var v2:({id:"b",mount:"/home",mountId:72,devices:["sdb"],state:"available",usedBytes:20,allocatedBytes:100,unallocatedBytes:400,physicalTotalBytes:1000})
 property var record:({id:"system:rootfs",category:"STORAGE",usage:20,metric:"20% USED",secondary:"100 / 500 GiB",detail:"FREE 400 GiB",role:"FILESYSTEM CAPACITY",filesystemMetadata:[w.v1,w.v2],contributors:[],contributorNote:"Synthetic",canDisconnect:false,canReconnect:false,canReboot:false})
 QtObject{id:monitorOwner
    property string savedSystemWatchSourceId:"";property string savedSystemWatchBoxId:"";property bool systemRebootArmed:false
    property int calls:0;property var systemContributorTermGate:null;property var memoryProcessGraph:[]
    function selectedResultIsSystemComponent(){return true}function selectedResult(){return w.record}
    function favoriteSourceItem(entry){return entry}function systemAccent(entry){return "#5B5FD4"}
    function isMonitorBoxFavorite(entry,box){return false}function toggleMonitorBoxFavorite(entry,box){calls++}
    function systemRateMetricParts(entry){return []}function systemIconFor(entry){return "D"}
    function systemComponentWarning(entry){return "SYNTHETIC"}function runSystemComponentAction(entry,action){calls++}
    function contributorRows(entry){return []}
 }
 Item{id:left;objectName:"actualSystem";width:w.width/3;height:w.height;visible:w.monitorOpen
    Monitor.SystemMonitorView{width:parent.width;height:parent.height;pinnedInstrument:true;psuTelemetry:null;psuActive:true;controller:monitorOwner}
 }
 CPU.CpuPlusStorageReclaimPane{id:cap;x:left.width;width:left.width;height:w.height;visible:w.storageOpen;selectedEntry:({id:w.record.id,filesystemMetadata:[w.v1,w.v2]})}
 CPU.CpuPlusMemoryActuatorPane{id:memory;objectName:"actualMemory";x:2*left.width;width:left.width;height:w.height;visible:w.memoryOpen;diagnosticSubject:"MEMORY"}
 Shared.ObservedGaugeMotion{id:direct;objectName:"directGauge";observation:w.directObservation}
 property var directObservation:({key:"x",known:true,fraction:.2,active:true,state:"normal"})
 function memorySample(avail,swapUsed,free=avail,total=1000){
    const s={total:total,available:avail,swap:200,free:200-swapUsed,some:0,full:0,swappiness:60,
        rows:[{name:"/dev/zram0",size:200,used:swapUsed,priority:100,kind:"ZRAM"}],
        ramDetails:{MemFree:free,AnonPages:100,Cached:100,Shmem:20,SReclaimable:10,SUnreclaim:10}};
    memory.sample=s;memory.lastGoodSample=s;memory.status="OBSERVED";
 }
 function publishSample(use,meta,unalloc,avail,swapUsed){
    v1=Object.assign({},v1,{usedBytes:meta,unallocatedBytes:unalloc});
    record=Object.assign({},record,{usage:use,filesystemMetadata:[v1,v2]});
    memorySample(avail,swapUsed);
 }
 function second(meta,raw,state="available"){
    v2=Object.assign({},v2,{usedBytes:meta,unallocatedBytes:raw,state:state});
 }
 function changeSystem(id,usage){record=Object.assign({},record,{id:id,usage:usage})}
 function memoryDetails(){memory.selectCapSection(2);memory.selectCapDetailSubject("RAM")}
 property int ownerCalls:monitorOwner.calls+StorageReclaim.calls
}
'''
    engine=QQmlEngine();engine.addImportPath(d);c=QQmlComponent(engine);c.setData(scene.encode(),QUrl.fromLocalFile(str(ROOT/'tests/cpuplus/ObservedGaugePortable.qml')))
    assert c.isReady(),[e.toString() for e in c.errors()]
    w=c.create();assert w is not None
    def settle(ms=340):QTest.qWait(ms)
    w.memorySample(500,40,500,1000);settle()
    def descendants(i):
        yield i
        for child in i.childItems():yield from descendants(child)
    def item(n,parent=None):
        hits=[i for i in descendants(parent or w.contentItem()) if i.objectName()==n and i.isVisible()]
        assert hits,n;return hits[0]
    def ratio(fill,bar=None,inset=6):
        f=item(fill);return f.width()/(item(bar).width()-inset if bar else f.parentItem().width())
    def values():
        return [ratio('systemMonitorUtilizationFill','systemMonitorUtilizationBar'),ratio('systemFilesystemMetadataBarFill','systemFilesystemMetadataBar'),ratio('cpuplusStorageUnallocatedBarFill','cpuplusStorageUnallocatedBar'),ratio('cpuplusRamAvailableFill','cpuplusRamAvailableBar'),ratio('cpuplusSwapUsedFill_zram')]
    def exact(actual,expected,reason):assert all(abs(a-b)<.001 for a,b in zip(actual,expected)),(reason,actual,expected)
    def click(n):
        i=item(n);p=i.mapToScene(QPointF(i.width()/2,i.height()/2)).toPoint();QTest.mouseClick(w,Qt.LeftButton,Qt.NoModifier,p);settle(20)
    start=[.2,.4,.5,.5,.2];end=[.8,.7,.7,.8,.7]
    exact(values(),start,'first observation snaps')
    for width in (900,1080):
        w.setWidth(width);settle(80)
        w.publishSample(80,70,700,800,140);settle(45)
        middle=values();assert all(a<m<b for a,m,b in zip(start,middle,end)),(width,middle)
        print("CPU_GAUGE_INTERMEDIATE",width,[round(x,3) for x in middle])
        w.setWidth(width+15);settle(12)
        middle=values()
        assert all(a<m<b for a,m,b in zip(start,middle,end)),middle
        cap=item('cpuplusStorageCapacityControls');assert cap.property('metadataFraction')==.7 and cap.property('physicalFraction')==.7
        assert '70 B / 100 B' in item('systemFilesystemMetadataValue',cap).property('text')
        assert item('systemMonitorUtilizationValue').property('plainValue')=='80.0%'
        # Interrupt in-flight motion, with no return to the initial fraction.
        w.publishSample(50,55,600,650,100);settle(35);retarget=values()
        assert all(min(a,b)-.01<=m<=max(a,b)+.01 for a,m,b in zip(middle,retarget,[.5,.55,.6,.65,.5])),retarget
        settle();exact(values(),[.5,.55,.6,.65,.5],'last real observation wins')
        w.publishSample(20,40,500,500,40);settle();exact(values(),start,'return')
    # A critical warning is immediate, including actual measured readout.
    w.publishSample(50,97,4,600,80);settle(15)
    assert abs(values()[1]-.97)<.001 and abs(values()[2]-.004)<.001
    assert item('systemFilesystemMetadataBarFill').property('color').name()=='#d16041'
    assert item('cpuplusStorageUnallocatedBarFill').property('color').name()=='#d16041'
    click('cpuplusStorageTarget-1');assert item('cpuplusStorageCapacityControls').property('volumeIdentity')=='["b",72,"/home"]'
    assert abs(values()[1]-.2)<.001 and abs(values()[2]-.4)<.001,'target change must snap'
    w.second(60,700,"available");settle(40);assert .2<values()[1]<.6
    w.second(60,700,'unavailable');settle(15);assert values()[1]==0 and 'UNAVAILABLE' in item('systemFilesystemMetadataValue',item('cpuplusStorageCapacityControls')).property('text')
    # Hidden views settle to their newest observation, not a replayed tween.
    w.second(20,400,"available");settle(20);w.second(80,700,"available");settle(35)
    w.setProperty('storageOpen',False);w.second(50,550,"available");settle(30);w.setProperty('storageOpen',True);settle(15)
    assert abs(values()[1]-.5)<.001 and abs(values()[2]-.55)<.001
    w.changeSystem('system:disk:other',33);settle(15);assert abs(values()[0]-.33)<.001
    # Actual RAM detail meters use the same normalized transition, not the
    # ordinary capacity target slider; no operation can be dispatched.
    w.memoryDetails();settle(100);detail=item('cpuplusRamMetricFill')
    before=detail.width()/(detail.parentItem().width()-4)
    w.memorySample(900,120,700,1000);settle(40)
    mid=detail.width()/(detail.parentItem().width()-4);assert min(before,.9)<mid<max(before,.9),(before,mid)
    settle();assert abs(detail.width()/(detail.parentItem().width()-4)-.9)<.001
    # Direct helper witness proves same-value publications don't restart a
    # tween; unavailable/hidden/identity transitions stop it immediately.
    gauge=w.findChild(QObject,'directGauge')
    assert gauge is not None
    def publish(key,value,known=True,active=True,state='normal'):
        w.setProperty('directObservation',{'key':key,'known':known,'fraction':value,'active':active,'state':state})
    publish('x',.8);settle(130);assert gauge.property('animating')
    publish('x',.8);settle(170);assert not gauge.property('animating') and abs(gauge.property('displayedFraction')-.8)<.001
    publish('x',.4);settle(30);publish('x',.4,active=False);assert not gauge.property('animating') and gauge.property('displayedFraction')==.4
    publish('new',.9);assert not gauge.property('animating') and gauge.property('displayedFraction')==.9
    publish('new',.3,known=False);assert gauge.property('displayedFraction')==0 and not gauge.property('animating')
    assert w.property('ownerCalls')==0
    print('CPU_OBSERVED_GAUGES_NATIVE_PASS five live fills, RAM details, rapid updates, exact final readout, warning/target/hide snap')
