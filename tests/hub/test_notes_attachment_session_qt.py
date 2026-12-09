import os
os.environ["QT_QPA_PLATFORM"]="offscreen"
from pathlib import Path
from PySide6.QtCore import QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlEngine, QQmlComponent
from PySide6.QtTest import QTest
app=QGuiApplication([])
engine=QQmlEngine()
root=Path(__file__).resolve().parents[2]
component=QQmlComponent(engine)
component.setData(b"""
import QtQuick
import "../../widgets/hub"
Item {
    property alias session: session
    property alias fake: fake
    QtObject {
        id: fake
        property bool attachmentBusy: false
        property var requests: []
        signal attachmentResolved(string ref,var receipt,string error)
        function requestAttachmentRead(ref) {
            if (attachmentBusy) return false;
            requests=requests.concat([ref]);
            attachmentBusy=true;
            return true;
        }
        function complete(ref,valid) {
            attachmentBusy=false;
            attachmentResolved(ref,valid?{ref:ref,bytes:3,base64:"YWJj"}:null,valid?"":"MISSING_ASSET");
        }
    }
    NoteAttachmentReadSession {id: session;store:fake;enabledForRead:true}
    function setRefs(refs) {session.segments=refs.map(r=>({kind:"attachment",ref:r}));}
    function complete(ref,valid) {fake.complete(ref,valid);}
    function receiptCount() {return Object.keys(session.receipts).length;}
    function requestCount() {return fake.requests.length;}
    function setEnabled(value) {session.enabledForRead=value;}
}
""",QUrl.fromLocalFile(str(root/"tests/hub/attachment_session_fixture.qml")))
assert component.isReady(),[e.toString() for e in component.errors()]
obj=component.create()
assert obj is not None,[e.toString() for e in component.errors()]
a="asset:"+"a"*64+".png"
b="asset:"+"b"*64+".svg"
c="asset:"+"c"*64+".png"
def drain(): QTest.qWait(60)
def count(): return obj.requestCount()
def receipts(): return obj.receiptCount()
obj.setRefs([a,a,b]);drain()
assert count()==1
obj.complete(a,True);drain()
assert count()==2 and receipts()==1
# Changing only duplicate occurrence counts must not re-request.
obj.setRefs([b,a,a]);drain()
assert count()==2 and receipts()==1
# New document while a read is pending; old completion must not populate it.
obj.setRefs([c]);drain()
assert receipts()==0 and count()==2
obj.complete(b,True);drain()
assert receipts()==0 and count()==3
obj.complete(c,True);drain()
assert receipts()==1
obj.setEnabled(False);drain()
assert receipts()==0 and count()==3
obj.setEnabled(True);drain()
assert count()==4
obj.complete(c,False);drain()
assert receipts()==0 and count()==4
drain()
assert count()==4
# Leaving READ before a request completes must ignore the result.
obj.setRefs([a]);drain()
assert count()==5
obj.setEnabled(False);obj.complete(a,True);drain()
assert receipts()==0 and count()==5
obj.deleteLater();drain()
print("R1d3f native READ session: dedup, stale completion, disable, missing and no retry PASS")
