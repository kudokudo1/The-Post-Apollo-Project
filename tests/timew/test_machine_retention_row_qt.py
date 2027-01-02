"""Actual TimeW stored action row and canonical native buttons at two widths."""
import os,tempfile
from pathlib import Path
os.environ.setdefault('QT_QPA_PLATFORM','offscreen');os.environ.setdefault('QT_QUICK_BACKEND','software')
from PySide6.QtCore import QObject,QUrl,QPointF,Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlComponent,QQmlEngine
from PySide6.QtTest import QTest
from PySide6.QtQuick import QQuickItem,QQuickWindow
ROOT=Path(__file__).resolve().parents[2]
s=(ROOT/'widgets/TimeW.qml').read_text();start=s.rfind('                            Row {',0,s.index('objectName: "machineCheckpointNoteSave"'));end=s.index('\n                        }\n\n                        TimeHashText',s.index('objectName:"machineCheckpointBurn"'));row=s[start:end]
app=QGuiApplication([])
with tempfile.TemporaryDirectory() as temp:
    q=Path(temp)/'Quickshell';q.mkdir();(q/'qmldir').write_text('module Quickshell\nStub 1.0 Stub.qml\nLazyLoader 1.0 LazyLoader.qml\n');(q/'Stub.qml').write_text('import QtQuick\nItem{}');(q/'LazyLoader.qml').write_text('import QtQuick\nItem{default property Component content;property bool active:false;readonly property Item item:null}')
    engine=QQmlEngine();engine.addImportPath(temp);c=QQmlComponent(engine)
    qml='''import QtQuick
import "../../components"
import "../../components/TimePunctuation.js" as TimePunctuation
Window{id:timew;width:360;height:100;visible:true
 property bool menuOpen:true;property bool machineNotesEditable:true;property bool machineNotesDirty:false;property bool machineNotesInputValid:true
 property string machineNotesStatus:"NOTES SAVED";property bool machineSaveBridgeBusy:false;property bool machineStoreBusy:false;property bool machineAutoRestoreBusy:false;property bool machineV2ReviewBusy:false;property bool machineApplyBusy:false;property bool machineNoteExpanded:false;property bool machineNotesLoaded:true
 property var machineSavedItem:({id:"synthetic-id"});property bool machineRetentionReady:!machineNotesDirty;property string last:"";property string lastToken:"";property int calls:0
 function machineRestoreSelectedCheckpoint(){last="restore"}
 function machineSaveNotes(){} function machineNotesCancel(){}
 function machineRetention(action,key,token=""){last=action+":"+key;lastToken=token;calls++;return true}
 function completeSyntheticBurn(){machineActiveBurn.finishBurn("synthetic-id",lastToken,true);machineSavedItem={id:"next-id"};}
 Item{width:timew.width;height:60
 '''+row+'''}}
'''
    c.setData(qml.encode(),QUrl.fromLocalFile(str(ROOT/'tests/fixtures/TimeWRetentionRowFixture.qml')));assert c.isReady(),c.errorString();w=c.create();assert w;QTest.qWait(120)
    def find(name):
        obj=w.findChild(QQuickItem,name);assert obj,name;return obj
    def click(obj,button=Qt.LeftButton):
        p=obj.mapToScene(QPointF(obj.width()/2,obj.height()/2)).toPoint();QTest.mouseClick(w,button,Qt.NoModifier,p);QTest.qWait(100)
    restore=find('machineCheckpointRestore');trash=find('machineCheckpointTrash');burn=find('machineCheckpointBurn')
    for size in (360,620):
        w.setWidth(size);QTest.qWait(100)
        assert restore.x()+restore.width()<=trash.x() and trash.x()+trash.width()<=burn.x() and burn.x()+burn.width()<=size and restore.width()>80
    click(trash);assert w.property('last')=='trash:synthetic-id' and w.property('calls')==1
    click(burn);assert burn.property('burnArmedState') and w.property('calls')==1
    QTest.qWait(300);click(burn);assert w.property('last')=='burn:synthetic-id' and w.property('calls')==2
    w.completeSyntheticBurn();QTest.qWait(100)
    assert burn.property("burnTargetKey")=="next-id" and w.property("calls")==2
    click(burn,Qt.RightButton)
    assert w.property("last")=="burn:next-id" and w.property("calls")==3
    w.close()
print('TIMEW RETENTION actual native row pointer, geometry 360/620, exact Trash, two-click left and one-click right Burn PASS')
