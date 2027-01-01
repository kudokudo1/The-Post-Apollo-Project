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
Window {id:w;width:240;height:400;visible:true;color:"#16051F"
 property var v1:({id:"a",mount:"/var",mountId:71,devices:["nvme0n1"],state:"available",usedBytes:96,allocatedBytes:100,unallocatedBytes:4,physicalTotalBytes:1000})
 property var v2:({id:"b",mount:"/home",mountId:72,devices:["sdb"],state:"available",usedBytes:30,allocatedBytes:100,unallocatedBytes:400,physicalTotalBytes:1000})
 CPU.CpuPlusStorageReclaimPane{id:p;anchors.fill:parent;selectedEntry:({id:"system:rootfs",filesystemMetadata:[w.v1,w.v2]})}
 property int presses:StorageReclaim.presses;property string armed:StorageReclaim.armedKey
 function unavailable(){v2=Object.assign({},v2,{state:"unavailable",usedBytes:null,allocatedBytes:null,unallocatedBytes:null,physicalTotalBytes:null})}
 function remove(){p.selectedEntry={id:"other",filesystemMetadata:[]}}
}'''
    engine=QQmlEngine();engine.addImportPath(path)
    component=QQmlComponent(engine);component.setData(qml.encode(),QUrl.fromLocalFile(str(ROOT/'storageNative.qml')))
    assert component.isReady(),[e.toString() for e in component.errors()]
    window=component.create();assert window is not None
    QTest.qWait(180)
    def item(n):
        def visit(obj):
            if obj.objectName()==n:return obj
            for child in obj.childItems():
                found=visit(child)
                if found is not None:return found
        i=visit(window.contentItem());assert i is not None,n;return i
    def click(n):
        i=item(n);assert i.isVisible(),n
        pos=i.mapToScene(QPointF(i.width()/2,i.height()/2));QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,pos.toPoint());QTest.qWait(80)
    pane=item('cpuplusStorageCapacityControls')
    pinned=item('cpuplusStoragePinned');footer=item('cpuplusStorageCapBottomRail');body=item('cpuplusStorageCapacityBody')
    captures=os.environ.get("PA_STORAGE_CAP_CAPTURE_DIR")
    for width,height in ((240,400),(360,620)):
        window.setWidth(width);window.setHeight(height);QTest.qWait(80)
        assert pinned.y()+pinned.height()<body.y()<body.y()+body.height()<=footer.y()
        assert abs(item('systemFilesystemMetadataBarFill').width()-(item('systemFilesystemMetadataBar').width()-6)*.96)<.01
        assert abs(item('cpuplusStorageUnallocatedBarFill').width()-(item('cpuplusStorageUnallocatedBar').width()-6)*.004)<.01
        if captures: assert window.grabWindow().save(str(Path(captures)/f"storage-{width}.png"))
        for label in ['TARGET','ACTIONS','DETAILS']:
            child=item('cpuplusStorageCap-'+label);assert child.width()>0 and child.x()+child.width()<=footer.width()+.01
    click('cpuplusStorageTarget-1');assert pane.property('volumeIdentity')=='["b",72,"/home"]'
    assert abs(pane.property('metadataFraction')-.3)<.01 and abs(pane.property('physicalFraction')-.4)<.01
    click('cpuplusStorageCap-ACTIONS');assert item('filesystemReclaimButton').isVisible()
    click('filesystemReclaimButton');assert window.property('presses')==1 and window.property('armed')=='b:72:/home'
    click('cpuplusStorageCap-DETAILS');assert not window.property('armed') and item('cpuplusStorageDetailsBody').isVisible()
    assert window.property('presses')==1
    window.unavailable();QTest.qWait(100)
    assert not pane.property('metadataKnown') and not pane.property('physicalKnown')
    assert item('systemFilesystemMetadataBarFill').width()==item('cpuplusStorageUnallocatedBarFill').width()==0
    click('cpuplusStorageCap-ACTIONS');assert not item('filesystemReclaimButton').property('available')
    window.remove();QTest.qWait(100);assert not item('cpuplusStorageActionsBody').isVisible()
    assert window.property('presses')==1 and not window.property('armed')
    print('CPU_STORAGE_CAP_NATIVE_PASS compact/wide exact bars, pinned footer, pointer target/actions/details and guarded unavailable')
