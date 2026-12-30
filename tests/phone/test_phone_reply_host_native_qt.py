"""Native actual prepared reply view -> kernel packet -> original -> inert provider."""
from pathlib import Path
import json
import os
import socket
import sys
import tempfile
from PySide6.QtCore import QObject, Signal, Slot, QUrl, Property
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlEngine, QQmlComponent
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"services/phone"))
from PhoneReplyHostFixture import (ReplyHostFixture, MARKER, CONTEXT, THREAD,
    OPERATION, serve_packet, process_start_ticks)

class Owner(QObject):
    replyOutcome=Signal(str,str,str,str)
    authorityChanged=Signal()
    @Property(int,notify=authorityChanged)
    def replyAuthorityRevision(self): return self.host.generation()
    def __init__(self,host):
        super().__init__()
        self.host=host
        self.a,self.b=socket.socketpair(socket.AF_UNIX,socket.SOCK_SEQPACKET)
        self.b.setsockopt(socket.SOL_SOCKET,socket.SO_PASSCRED,1)
        self.peer=(os.getpid(),os.getuid(),os.getgid(),process_start_ticks(os.getpid()))
    def call(self,op,**kw):
        self.a.send(json.dumps(dict(op=op,**kw)).encode())
        serve_packet(self.host,self.b,self.peer)
        return json.loads(self.a.recv(16384))
    @Slot(str,str,result=bool)
    def canReply(self,c,t):
        return c==CONTEXT and t==THREAD and self.call("status")["state"]=="FIXTURE_SEND_READY"
    @Slot(str,str,str,result=str)
    def reserveReply(self,c,t,b):
        return self.call("prepare",context=c,conversation=t,body=b).get("operationId","")
    @Slot(str)
    def dispatchReply(self,oid):
        result=self.call("dispatch",operationId=oid)
        self.replyOutcome.emit(oid,CONTEXT,THREAD,result["state"])

app=QGuiApplication([])
with tempfile.TemporaryDirectory(prefix="postapollo-phone-reply-",dir="/tmp") as path:
    root=Path(path);marker=root/".reply-fixture";marker.write_text(MARKER);marker.chmod(0o600)
    host=ReplyHostFixture(root)
    owner=Owner(host)
    engine=QQmlEngine()
    engine.rootContext().setContextProperty("testOwner",owner)
    engine.rootContext().setContextProperty("testContext",CONTEXT)
    engine.rootContext().setContextProperty("testThread",THREAD)
    component=QQmlComponent(engine)
    component.setData(b'''
import QtQuick
import "../../services/messaging/adapters"
Item {
    property QtObject view: BlueFerryReplyView {
        contextKey: testContext
        conversationId: testThread
        readVisible: true
    }
    Connections {
        target: testOwner
        function onReplyOutcome(operationId, context, conversation, state) {
            view.acceptResult(operationId, context, conversation, state)
        }
    }
    function locked() {
        view.host = testOwner
        return !view.canSend && !view.requestReply(testThread, "fictional")
    }
    function granted() { return view.canSend }
    function send() { return view.requestReply(testThread, "fictional") }
}
''',QUrl.fromLocalFile(str(ROOT/"tests/phone/reply_host_witness.qml")))
    obj=component.create()
    assert obj is not None,[e.toString() for e in component.errors()]
    assert obj.locked()
    host.grant_fixture(OPERATION,confirmed=True)
    owner.authorityChanged.emit()
    assert obj.granted()
    assert obj.send()
    view=obj.property("view")
    assert view.property("successSerial")==1 and len(host.source.calls)==1
    host.revoke_fixture()
    owner.authorityChanged.emit()
    assert not obj.granted() and not obj.send()
    host.grant_fixture(OPERATION,confirmed=True)
    owner.authorityChanged.emit()
    assert obj.granted()
    host.source.outcome="unknown"
    assert obj.send()
    assert view.property("unknownHold") and len(host.source.calls)==2
    assert not obj.send() and len(host.source.calls)==2
    owner.a.close();owner.b.close();host.close()
print("PASS native QML -> kernel credentialed IPC -> exact provider call -> scoped receipt/UNKNOWN")
