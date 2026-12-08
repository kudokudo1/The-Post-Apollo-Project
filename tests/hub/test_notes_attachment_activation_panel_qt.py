"""Native activation panel with asynchronous mock authority."""
import os
os.environ["QT_QPA_PLATFORM"]="offscreen"
from pathlib import Path
from PySide6.QtCore import QUrl,QObject
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlEngine,QQmlComponent
from PySide6.QtTest import QTest
app=QGuiApplication([])
engine=QQmlEngine()
root=Path(__file__).resolve().parents[2]
component=QQmlComponent(engine)
component.setData(b"""
import QtQuick
import "../../widgets/hub"
Item {
    width:600; height:300
    QtObject {
        id: fake
        objectName:"activationFake"
        property bool attachmentActivationReady:true
        property bool attachmentBusy:false
        property string sourceHash:"ABSENT"
        property int inspections:0
        property int backups:0
        property int activations:0
        signal attachmentActivationResult(string operation,var receipt,string error)
        function requestActivationInspection() {
            if(attachmentBusy) return false;
            inspections++; attachmentBusy=true; return true;
        }
        function requestActivationBackup(review) {
            if(attachmentBusy || review.sourceHash!==sourceHash) return false;
            backups++; attachmentBusy=true; return true;
        }
        function requestReviewedActivation(receipt) {
            if(attachmentBusy || receipt.sourceHash!==sourceHash) return false;
            activations++; attachmentBusy=true; return true;
        }
    }
    NoteAttachmentActivationPanel {
        id:panel
        objectName:"activationPanel"
        anchors.fill:parent
        store:fake
        contextActive:true
        onCloseRequested:contextActive=false
    }
    function finish(op,error,policy,badHash) {
        fake.attachmentBusy=false;
        let data={sourceHash:fake.sourceHash,attachmentPolicy:policy,
            notes:2,references:1,assets:1,assetBytes:100,
            backupHash:(badHash?"b":"a").repeat(64),backupBytes:256};
        fake.attachmentActivationResult(op,error?null:data,error);
    }
}
""",QUrl.fromLocalFile(str(root/"tests/hub/activation_panel_fixture.qml")))
assert component.isReady(),[e.toString() for e in component.errors()]
obj=component.create()
assert obj is not None,[e.toString() for e in component.errors()]
panel=obj.findChild(QObject,"activationPanel")
fake=obj.findChild(QObject,"activationFake")
inspect=obj.findChild(QObject,"inspectActivation")
backup=obj.findChild(QObject,"backupActivation")
enable=obj.findChild(QObject,"confirmActivation")
back=obj.findChild(QObject,"backActivation")
assert all(x is not None for x in (panel,fake,inspect,backup,enable,back))
def drain(): QTest.qWait(20)
def enabled(button): return button.property("enabled")
def click(button):
    assert enabled(button)
    button.clicked.emit();drain()
def finish(op,error="",policy="legacy",bad=False):
    obj.finish("attachment_"+op,error,policy,bad);drain()
def phase(): return panel.property("phase")
def reviewed():
    click(inspect);finish("preflight")
    assert phase()=="inspected" and enabled(backup) and not enabled(enable)
def backed():
    reviewed();click(backup);finish("backup")
    assert phase()=="backed" and enabled(enable)
assert fake.property("inspections")==0 and not enabled(backup) and not enabled(enable)
fake.setProperty("attachmentActivationReady",False);drain()
assert not enabled(inspect)
fake.setProperty("attachmentActivationReady",True);drain()
click(inspect)
assert not enabled(back) and not enabled(backup)
panel.setProperty("contextActive",False);panel.setProperty("contextActive",True)
finish("preflight")
assert phase()=="idle" and not enabled(backup)
reviewed();click(back)
assert phase()=="idle" and not enabled(backup)
panel.setProperty("contextActive",True);drain()
reviewed();click(backup);finish("backup","BACKUP_REQUIRED")
assert phase()=="idle" and not enabled(enable)
backed();fake.setProperty("sourceHash","c"*64);drain()
assert not enabled(enable) and phase()=="idle"
backed();click(enable);finish("activate","RESULT_NOT_CONFIRMED")
assert phase()=="idle" and not enabled(enable)
backed();click(enable);finish("activate",policy="strict",bad=True)
assert phase()=="idle" and not enabled(enable)
backed();click(enable);finish("activate",policy="strict")
assert phase()=="strict" and not enabled(enable)
assert panel.property("message")=="STRICT POLICY CONFIRMED // RELOAD REQUIRED"
assert fake.property("activations")==3
click(inspect);finish("preflight",policy="strict")
assert phase()=="strict" and not enabled(backup) and not enabled(enable)
obj.deleteLater();drain()
print("R1d6 native activation panel: independent gate, explicit stages, cancel, stale context/source, errors, receipt mismatch and strict confirmation PASS")
