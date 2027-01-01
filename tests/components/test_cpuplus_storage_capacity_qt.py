#!/usr/bin/env python3
"""Native Qt actual Storage CAP UI; only the external authorization service is replaced."""
import os
import tempfile
from pathlib import Path
os.environ.setdefault('QT_QPA_PLATFORM','offscreen')
os.environ.setdefault('QT_QUICK_BACKEND','software')
from PySide6.QtCore import QObject, QPointF, Qt, QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlComponent, QQmlEngine
from PySide6.QtQuick import QQuickItem
from PySide6.QtTest import QTest
ROOT=Path(__file__).resolve().parents[2]
app=QGuiApplication([])
with tempfile.TemporaryDirectory() as path:
    module=Path(path)/'qs/services/storage';module.mkdir(parents=True)
    (module/'qmldir').write_text('module qs.services.storage\nsingleton StorageReclaim 1.0 StorageReclaim.qml\n')
    (module/'StorageReclaim.qml').write_text('''pragma Singleton
import QtQuick
QtObject {
 property bool ready:true;property bool checked:true;property bool busy:false;property bool waiting:false
 property string armedKey:"";property string targetKey:"";property string feedback:"";property string capacityOutcome:""
 property int presses:0;property int checks:0
 function bytes(n){return n+" B"}
 function key(v){return v?.state==="available"&&v.mountId>0?v.id+":"+v.mountId+":"+v.mount:""}
 function disarm(){armedKey=""}
 function checkHost(){checks++}
 function press(v){presses++;armedKey=key(v)}
}''')
    qml='''import QtQuick
import QtQuick.Window
import qs.services.storage
import "'''+(ROOT/'widgets/cpuplus').as_uri()+'''" as CPU
import "'''+(ROOT/'widgets/appcontrol').as_uri()+'''" as Monitor
Window {id:w;width:488;height:400;visible:true;color:"#16051F"
 property var v1:({id:"a",mount:"/var",mountId:71,devices:["nvme0n1"],state:"available",usedBytes:96,allocatedBytes:100,unallocatedBytes:4,physicalTotalBytes:1000})
 property var v2:({id:"b",mount:"/home",mountId:72,devices:["sdb"],state:"available",usedBytes:30,allocatedBytes:100,unallocatedBytes:400,physicalTotalBytes:1000})
 property bool legacy:false
 property var selected:({id:"system:rootfs",category:"STORAGE",usage:80,metric:"80% USED",secondary:"400 / 500 GiB",detail:"FREE 100 GiB",role:"FILESYSTEM CAPACITY",filesystemMetadata:[w.v1,w.v2],contributors:[],contributorNote:"Synthetic",canDisconnect:false,canReconnect:false,canReboot:false})
 QtObject{id:monitorOwner
    property string savedSystemWatchSourceId:"";property string savedSystemWatchBoxId:"";property bool systemRebootArmed:false
    property int calls:0;property var systemContributorTermGate:null;property var memoryProcessGraph:[]
    function selectedResultIsSystemComponent(){return true}
    function selectedResult(){return w.selected}
    function favoriteSourceItem(entry){return entry}
    function systemAccent(entry){return "#5B5FD4"}
    function isMonitorBoxFavorite(entry,box){return false}
    function toggleMonitorBoxFavorite(entry,box){calls++}
    function systemRateMetricParts(entry){return []}
    function systemIconFor(entry){return "D"}
    function systemComponentWarning(entry){return "SYNTHETIC"}
    function runSystemComponentAction(entry,action){calls++}
    function contributorRows(entry){return []}
 }
 Item{id:left;objectName:"actualCpuLeft";width:(w.width-8)/2;height:w.height;visible:!w.legacy
    Monitor.SystemMonitorView{width:parent.width;height:parent.height;pinnedInstrument:true;psuTelemetry:null;psuActive:true;controller:monitorOwner}
 }
 Item{objectName:"legacyAppControlLeft";width:left.width;height:left.height;visible:w.legacy
    Monitor.SystemMonitorView{width:parent.width;height:parent.height;pinnedInstrument:false;psuTelemetry:null;psuActive:true;controller:monitorOwner}
 }
 CPU.CpuPlusStorageReclaimPane{id:p;x:left.width+8;width:left.width;height:w.height;selectedEntry:w.selected}
 property int presses:StorageReclaim.presses;property string armed:StorageReclaim.armedKey
 property int monitorCalls:monitorOwner.calls
 function unavailable(){v2=Object.assign({},v2,{state:"unavailable",usedBytes:null,allocatedBytes:null,unallocatedBytes:null,physicalTotalBytes:null})}
 function remove(){p.selectedEntry={id:"other",filesystemMetadata:[]}}
}'''
    engine=QQmlEngine();engine.addImportPath(path)
    component=QQmlComponent(engine);component.setData(qml.encode(),QUrl.fromLocalFile(str(ROOT/'storageNative.qml')))
    assert component.isReady(),[e.toString() for e in component.errors()]
    window=component.create();assert window is not None
    QTest.qWait(180)
    def items(n,scope=None):
        def visit(obj):
            if obj.objectName()==n:yield obj
            for child in obj.childItems():yield from visit(child)
        return list(visit(scope or window.contentItem()))
    def item(n,scope=None):
        found=items(n,scope);assert found,n;return found[0]
    def click(n):
        i=item(n);assert i.isVisible(),n
        pos=i.mapToScene(QPointF(i.width()/2,i.height()/2));QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,pos.toPoint());QTest.qWait(80)
    pane=item('cpuplusStorageCapacityControls')
    pinned=item('cpuplusStoragePinned');footer=item('cpuplusStorageCapBottomRail');body=item('cpuplusStorageCapacityBody')
    captures=os.environ.get("PA_STORAGE_CAP_CAPTURE_DIR")
    for width,height in ((240,400),(360,620)):
        window.setWidth(2*width+8);window.setHeight(height);QTest.qWait(80)
        left=item("actualCpuLeft");section=item("systemFilesystemMetadata",left)
        assert not items("systemFilesystemMetadataBar",left),"duplicate CPU left meter still mounted"
        assert [i.property("plainValue") for i in items("systemFilesystemMetadataHeading",left)]==["FILESYSTEM METADATA // BTRFS /var","FILESYSTEM METADATA // BTRFS /home"]
        assert [i.property("plainValue") for i in items("systemFilesystemMetadataValue",left)]==["96 B / 100 B USED","30 B / 100 B USED"]
        assert [i.property("plainValue") for i in items("systemFilesystemUnallocated",left)]==["DEVICE UNALLOCATED // 4 B","DEVICE UNALLOCATED // 400 B"]
        assert section.width()>0 and section.height()>0
        # In software Qt, the slash-styled text must actually paint rather
        # than merely report its accessible/raw property. Sample the first
        # observed mount heading inside its real mapped bounding box.
        heading=item("systemFilesystemMetadataHeading",left)
        image=window.grabWindow();origin=heading.mapToScene(QPointF(0,0)).toPoint()
        ink=heading.property("color")
        assert any(abs(image.pixelColor(x,y).red()-ink.red())<45 and abs(image.pixelColor(x,y).green()-ink.green())<45 and abs(image.pixelColor(x,y).blue()-ink.blue())<45
            for x in range(max(0,origin.x()),min(image.width(),origin.x()+int(heading.width())))
            for y in range(max(0,origin.y()),min(image.height(),origin.y()+int(heading.height())))),"left mount label did not paint"
        assert pinned.y()+pinned.height()<body.y()<body.y()+body.height()<=footer.y()
        assert abs(item('systemFilesystemMetadataBarFill',pane).width()-(item('systemFilesystemMetadataBar',pane).width()-6)*.96)<.01
        assert abs(item('cpuplusStorageUnallocatedBarFill',pane).width()-(item('cpuplusStorageUnallocatedBar',pane).width()-6)*.004)<.01
        if captures: assert window.grabWindow().save(str(Path(captures)/f"storage-{width}.png"))
        for label in ['TARGET','ACTIONS','DETAILS']:
            child=item('cpuplusStorageCap-'+label);assert child.width()>0 and child.x()+child.width()<=footer.width()+.01
    window.setProperty("legacy",True);QTest.qWait(80)
    legacy=item("legacyAppControlLeft");meter=item("systemFilesystemMetadataBar",legacy)
    assert meter.isVisible() and abs(meter.property("fraction")-.96)<.01
    legacyFill=item("systemFilesystemMetadataFill",meter)
    assert abs(legacyFill.width()-meter.property("interiorWidth")*.96)<.01 and legacyFill.x()==3 and legacyFill.y()==3
    window.setProperty("legacy",False);QTest.qWait(80)
    click('cpuplusStorageTarget-1');assert pane.property('volumeIdentity')=='["b",72,"/home"]'
    assert abs(pane.property('metadataFraction')-.3)<.01 and abs(pane.property('physicalFraction')-.4)<.01
    click('cpuplusStorageCap-ACTIONS');assert item('filesystemReclaimButton').isVisible()
    click('filesystemReclaimButton');assert window.property('presses')==1 and window.property('armed')=='b:72:/home'
    click('cpuplusStorageCap-DETAILS');assert not window.property('armed') and item('cpuplusStorageDetailsBody').isVisible()
    assert window.property('presses')==1
    window.unavailable();QTest.qWait(100)
    assert not pane.property('metadataKnown') and not pane.property('physicalKnown')
    assert item('systemFilesystemMetadataBarFill',pane).width()==item('cpuplusStorageUnallocatedBarFill',pane).width()==0
    click('cpuplusStorageCap-ACTIONS');assert not item('filesystemReclaimButton').property('available')
    window.remove();QTest.qWait(100);assert not item('cpuplusStorageActionsBody').isVisible()
    assert window.property('presses')==1 and not window.property('armed') and window.property('monitorCalls')==0
    print('CPU_STORAGE_CAP_NATIVE_PASS compact/wide left identity/readouts without duplicate meter, legacy AppControl retained, right exact bars and pointer target/actions/details')
