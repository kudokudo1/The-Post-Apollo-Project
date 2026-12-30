"""Native actual QML reply owner seam; only inert in-memory host."""
from pathlib import Path
import sys
from PySide6.QtCore import QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlEngine, QQmlComponent
root=Path(__file__).resolve().parents[2]
app=QGuiApplication([])
engine=QQmlEngine()
component=QQmlComponent(engine)
component.setData(b'''
import QtQuick
import "../../services/messaging/adapters"
QtObject {
    id: fixture
    property int sends: 0
    property QtObject inert: QtObject {
        readonly property int replyAuthorityRevision: 1
        function canReply(c, t) { return c === "context" && t === "thread"; }
        function reserveReply(c, t, b) { return b === "fictional" ? "fixture-original-001" : ""; }
        function dispatchReply(id) { fixture.sends++; }
    }
    property BlueFerryReplyView view: BlueFerryReplyView {
        contextKey: "context"
        conversationId: "thread"
        readVisible: true
    }
    function run() {
        if (view.canSend || view.requestReply("thread", "fictional")) return false;
        view.host = inert;
        if (!view.canSend || view.requestReply("wrong", "fictional")) return false;
        if (!view.requestReply("thread", "fictional") || !view.sending || sends !== 1) return false;
        if (view.requestReply("thread", "fictional") || view.acceptResult("wrong","context","thread","PROVIDER_ACCEPTED")) return false;
        view.conversationId = "other";
        if (!view.acceptResult("fixture-original-001","context","thread","PROVIDER_ACCEPTED") || view.successSerial !== 0) return false;
        view.conversationId = "thread";
        if (view.successSerial !== 1 || !view.requestReply("thread","fictional")) return false;
        view.acceptResult("fixture-original-001","context","thread","UNKNOWN");
        view.contextKey = "new";
        view.host = null;
        if (!view.unknownHold || view.canSend || sends !== 2) return false;
        return true;
    }
}
''',QUrl.fromLocalFile(str(root/"tests/phone/reply_witness.qml")))
obj=component.create()
assert obj is not None, [e.toString() for e in component.errors()]
assert obj.run(), "reply native fixture failed"
print("PASS: actual QML reply intent, exact scoped receipt, and unknown hold")
