import QtQuick
import Quickshell
import Quickshell.Io

// Explicit PX-7 saved-take patch only. Endpoints must already be provided
// by the patch host. No processes, default-sink writes or device provisioning.
Item {
    id: patch
    property bool armed: false
    property var replay: null
    property var ports: ({})
    property int slot: -1
    property bool requiresSocket: false
    property string deviceId: ""
    property string message: ""
    property var recorderInput: null
    property bool recorderCableClosed: false
    property bool recorderRoute: false
    property string recorderRouteKey: ""
    property bool transportPanelClosed: false
    property int routeEpoch: 0
    onSlotChanged: ++routeEpoch
    onDeviceIdChanged: ++routeEpoch
    onRecorderRouteChanged: ++routeEpoch
    onRequiresSocketChanged: ++routeEpoch

    function receiverSeatIdentity() {
        const socket = socketAt(slot);
        if (!requiresSocket || recorderRoute || recorderRouteKey || slot < 0 || !deviceId
                || typeof socket?.qt_device_id !== "string" || String(socket.qt_device_id) !== deviceId) return null;
        return {owner: "px7-receiver-replay", socket: socket.id, device: deviceId, epoch: routeEpoch};
    }
    function matchesReceiverSeat(expected) {
        const now = receiverSeatIdentity();
        return !!now && now.owner === expected?.owner && now.socket === expected.socket
            && now.epoch === expected.epoch && now.device === expected.device;
    }
    function detachClosedReceiverSeat(expected) {
        // The closing transport stops playback/capture and is unloaded.
        // Do not revive it or bypass prepareSocketPatch on a live owner.
        if (!transportPanelClosed || replay || !matchesReceiverSeat(expected)) return false;
        deviceId = "";
        slot = -1;
        message = "RECEIVER UNPLUGGED / CHOOSE AN OUTPUT";
        // requiresSocket remains true, just as in unplug(): no fallback.
        return true;
    }

    readonly property bool recorderRouteReady: !!recorderRouteKey && recorderCableClosed
        && recorderInput?.key === recorderRouteKey
    readonly property string resolvedDeviceId: recorderRoute
        ? (recorderRouteReady ? recorderInput.deviceId : "") : deviceId
    readonly property bool attached: slot >= 0 || !!recorderRouteKey

    function attachRecorderInput() {
        const source = ports["px7:replay-out"], input = ports["px6:rec-in"];
        if (source?.direction !== "out" || input?.direction !== "in"
                || source?.signal !== "stereo" || input?.signal !== source?.signal
                || input?.mixer_strip !== "rec" || !recorderCableClosed || !recorderInput?.key
                || !replay?.findPlaybackOutput(recorderInput.deviceId)) {
            message = "PX-6 REC / CHOOSE A SPEAKER AND ENABLE MIX";
            return false;
        }
        if (recorderRouteKey === recorderInput.key) return true;
        if (replay?.prepareSocketPatch() !== true) {
            message = "STOP RECORDING OR SCRUBBING BEFORE PATCHING";
            return false;
        }
        slot = -1;
        deviceId = "";
        recorderRoute = true;
        recorderRouteKey = recorderInput.key;
        requiresSocket = true;
        message = "PX-7 PATCHED TO PX-6 REC";
        return true;
    }

    onRecorderInputChanged: {
        // Reappearance of a similarly named or newly selected sink is not a new cable drop.
        if (recorderRouteKey && recorderInput?.key !== recorderRouteKey)
            unplugRecorderInput();
    }

    function unplugRecorderInput() {
        if (!recorderRouteKey) return false;
        replay?.prepareSocketPatch();
        recorderRouteKey = "";
        deviceId = "";
        message = "PX-6 REC UNPLUGGED / PLAYBACK PAUSED";
        return true;
    }
    readonly property string unplugChoice: ":receiver-unplug"

    FileView {
        path: patch.armed || patch.recorderInput ? Quickshell.shellPath("scripts/audio/media_deck_patch_sockets.json") : ""
        onLoaded: patch.readCatalogue(text())
    }

    function readCatalogue(raw) {
        let next = {};
        try {
            const doc = JSON.parse(raw);
            if (doc.version === 1 && Array.isArray(doc.ports)) {
                for (const p of doc.ports) {
                    if (typeof p.id !== "string" || next[p.id]) throw Error("duplicate port");
                    next[p.id] = p;
                }
            }
        } catch (_) { next = {}; }
        ports = next;
    }

    function socketAt(index) {
        return Number.isInteger(index) && index >= 0 ? ports["receiver:in-" + (index + 1)] : null;
    }

    function targetDevice(index) {
        const source = ports["px7:replay-out"], target = socketAt(index);
        if (!armed || source?.direction !== "out" || target?.direction !== "in"
                || source.signal !== "stereo" || target.signal !== source.signal
                || typeof target.qt_device_id !== "string" || !target.qt_device_id)
            return null;
        // The stable, declared backend ID is authoritative; no name/label fallback.
        return replay?.findPlaybackOutput(target.qt_device_id) ?? null;
    }

    function attach(index) {
        const destination = targetDevice(index);
        if (!destination) { message = "RECEIVER INPUT UNAVAILABLE"; return false; }
        if (requiresSocket && slot === index && deviceId === String(destination.id)) return true;
        if (replay?.prepareSocketPatch() !== true) {
            message = "STOP RECORDING OR SCRUBBING BEFORE PATCHING";
            return false;
        }
        recorderRoute = false;
        recorderRouteKey = "";
        deviceId = String(destination.id);
        slot = index;
        requiresSocket = true;
        message = "PX-7 PATCHED TO RECEIVER IN " + (index + 1);
        return true;
    }

    function unplug() {
        if (recorderRouteKey) return unplugRecorderInput();
        if (!requiresSocket || slot < 0 || replay?.prepareSocketPatch() !== true) return false;
        // Keep receiver mode armed but with no destination. No fallback playback.
        deviceId = "";
        slot = -1;
        message = "RECEIVER UNPLUGGED / CHOOSE AN OUTPUT";
        return true;
    }

    function useNormalOutput() {
        if (!requiresSocket) return true;
        if (replay?.prepareSocketPatch() !== true) return false;
        recorderRoute = false;
        recorderRouteKey = "";
        requiresSocket = false;
        slot = -1;
        deviceId = "";
        message = "";
        return true;
    }
}
