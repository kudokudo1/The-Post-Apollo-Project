import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: inbox
    visible: false
    required property string link
    required property var output
    property var active: null
    property var receipt: null
    property string clearPending: ""
    property string notice: ""
    property int sequence: 0
    readonly property bool available: !!link && !active && !receipt && !worker.running
    function scoped(current) {
        return current && current.request.output === output && !!link && current.link === link
            && current.request.stillSelected();
    }
    function receive(request) {
        if (!available || !request || typeof request.finish !== "function"
                || typeof request.stillSelected !== "function" || request.link !== link
                || request.output !== output || !request.stillSelected()
                || !Number.isSafeInteger(request.bytes) || request.bytes < 12 || request.bytes > 268435456
                || !Array.isArray(request.identity) || request.identity.length !== 2) {
            request?.finish?.(false, "USB-C TRANSFER NOT AVAILABLE");
            return false;
        }
        const token = String(++sequence);
        active = {request, link, token};
        notice = "USB-C / RECEIVING";
        worker.exec(["/usr/bin/python3","-B",Quickshell.shellPath("scripts/media/credenza_optical_usb.py"),
            request.path,request.folder,String(request.bytes),request.modified,
            request.identity[0],request.identity[1],token]);
        return true;
    }
    function cancel(reason) {
        const current = active;
        if (!current) return;
        active = null;
        notice = reason;
        worker.write("cancel\n");
        current.request.finish(false,reason);
    }
    onLinkChanged: if (active && !scoped(active)) cancel("USB-C / CONNECTION CHANGED")
    onOutputChanged: if (active && !scoped(active)) cancel("USB-C / DESTINATION CHANGED")
    function clear() {
        if (!receipt || clearPending || verification.running) return;
        clearPending = receipt.token;
        notice = "USB-C / CLEARING";
        worker.write("clear " + clearPending + "\n");
    }
    function verify() {
        if (!receipt || clearPending || verification.running) return;
        notice = "USB-C / CHECKING RECEIPT";
        verification.expectedToken = receipt.token;
        verification.exec(["/usr/bin/python3","-B",Quickshell.shellPath("scripts/media/hifi_choose_video.py"),
            "--verify",receipt.media.path,receipt.media.identity]);
    }
    Process {
        id: worker
        stdinEnabled: true
        onStarted: if (!inbox.active) worker.write("cancel\n")
        stdout: SplitParser {
            onRead: line => {
                let reply;
                try { reply = JSON.parse(line); } catch (_) { return; }
                if (reply.state === "cleared" && reply.token === inbox.clearPending) {
                    inbox.clearPending = "";
                    inbox.receipt = null;
                    inbox.notice = "";
                    return;
                }
                const current = inbox.active;
                if (!current) return;
                if (reply.state === "failed") {
                    inbox.cancel("USB-C / " + (reply.reason || "TRANSFER FAILED"));
                    return;
                }
                if (reply.token !== current.token) return;
                if (!inbox.scoped(current)) {
                    inbox.cancel("USB-C / SOURCE OR CONNECTION CHANGED");
                    return;
                }
                if (reply.state === "staged" && reply.bytes === current.request.bytes) {
                    worker.write("commit " + current.token + "\n");
                    return;
                }
                if (reply.state !== "received") return;
                const media = reply.receipt;
                if (!/^\/.*\/post-apollo-optical-usb-[^/]+\/received[.]mp4$/.test(media?.path || "")
                        || !/^[0-9]+(:[0-9]+){4}$/.test(media?.identity || "")
                        || media?.fileSizeBytes !== current.request.bytes
                        || reply.sourceName !== current.request.name) {
                    inbox.cancel("USB-C / INVALID RECEIPT");
                    return;
                }
                inbox.active = null;
                inbox.receipt = Object.freeze({media, token:current.token, name:current.request.name,
                    bytes:current.request.bytes});
                inbox.notice = "USB-C / RECEIVED";
                current.request.finish(true, "USB-C SENT " + current.request.bytes + " B TO OPTICAL");
            }
        }
        onExited: {
            if (inbox.active) inbox.cancel("USB-C / TRANSFER INTERRUPTED");
            inbox.clearPending = "";
            if (inbox.receipt) {
                inbox.receipt = null;
                inbox.notice = "USB-C / RECEIPT NO LONGER AVAILABLE";
            }
        }
    }
    Process {
        id: verification
        property string expectedToken: ""
        onExited: code => {
            if (expectedToken && expectedToken === inbox.receipt?.token)
                inbox.notice = code === 0 ? "USB-C / MP4 VERIFIED (NOT SEATED)" : "USB-C / RECEIPT COULD NOT VERIFY";
            expectedToken = "";
        }
    }
}
