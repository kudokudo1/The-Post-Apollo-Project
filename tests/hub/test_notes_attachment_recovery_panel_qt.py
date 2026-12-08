"""Native Qt recovery panel with a controlled asynchronous authority."""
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
    width: 600; height: 300
    property alias panel: panel
    property alias fake: fake
    QtObject {
        id: fake
        objectName: "recoveryFake"
        property bool attachmentRecoveryReady: true
        property bool attachmentBusy: false
        property string sourceHash: "ABSENT"
        property int inspections: 0
        property int recoveries: 0
        signal attachmentRecoveryResult(string operation,var receipt,string error)
        function requestRecoveryInspection() {
            if (attachmentBusy) return false;
            inspections++; attachmentBusy=true; return true;
        }
        function requestReviewedRecovery(review) {
            if (attachmentBusy || review.sourceHash!==sourceHash) return false;
            recoveries++; attachmentBusy=true; return true;
        }
    }
    NoteAttachmentRecoveryPanel {
        id: panel
        objectName: "recoveryPanel"
        anchors.fill: parent
        store: fake
        contextActive: true
        onCloseRequested: contextActive=false
    }
    function finishInspection(count,error) {
        fake.attachmentBusy=false;
        fake.attachmentRecoveryResult("attachment_inspect",error?null:{sourceHash:fake.sourceHash,stages:count,reviewHash:"a".repeat(64)},error);
    }
    function finishRecovery(error) {
        fake.attachmentBusy=false;
        fake.attachmentRecoveryResult("attachment_recover",error?null:{sourceHash:fake.sourceHash,removedStages:2,reviewHash:"a".repeat(64)},error);
    }
}
""",QUrl.fromLocalFile(str(root/"tests/hub/recovery_panel_fixture.qml")))
assert component.isReady(),[e.toString() for e in component.errors()]
obj=component.create()
assert obj is not None,[e.toString() for e in component.errors()]
panel=obj.findChild(QObject,"recoveryPanel");fake=obj.findChild(QObject,"recoveryFake")
assert panel is not None and fake is not None
inspect=obj.findChild(QObject,"inspectRecovery")
recover=obj.findChild(QObject,"confirmRecovery")
back=obj.findChild(QObject,"backRecovery")
assert inspect and recover and back
def drain(): QTest.qWait(20)
def click(button):
    assert button.property("enabled")
    button.clicked.emit();drain()
def phase(): return panel.property("phase")
def enabled(button): return button.property("enabled")
assert not enabled(recover)
click(inspect)
assert phase()=="inspecting" and not enabled(recover) and not enabled(back)
obj.finishInspection(2,"");drain()
assert phase()=="review" and enabled(recover) and fake.property("recoveries")==0
click(back)
assert not enabled(recover) and phase()=="idle"
panel.setProperty("contextActive",True);drain()
click(inspect)
panel.setProperty("contextActive",False)
panel.setProperty("contextActive",True)
obj.finishInspection(2,"");drain()
assert phase()=="idle" and not enabled(recover)
click(inspect);obj.finishInspection(2,"");drain()
fake.setProperty("sourceHash","b"*64);drain()
assert not enabled(recover)
click(inspect);obj.finishInspection(2,"");drain()
click(recover)
assert phase()=="recovering" and fake.property("recoveries")==1 and not enabled(recover)
obj.finishRecovery("RESULT_NOT_CONFIRMED");drain()
assert phase()=="idle" and not enabled(recover)
assert "INSPECT AGAIN" in panel.property("message")
click(inspect);obj.finishInspection(2,"");drain();click(recover)
obj.finishRecovery("");drain()
assert "2 TEMPORARY FILE(S) REMOVED // CONFIRMED"==panel.property("message")
assert fake.property("recoveries")==2 and not enabled(recover)
click(inspect);obj.finishInspection(0,"");drain()
assert panel.property("message")=="NO INTERRUPTED FILES" and not enabled(recover)
obj.deleteLater();drain()
print("R1d4 native recovery panel: explicit review, cancel, reopen, stale source, uncertain result, confirmed cleanup and empty inventory PASS")
