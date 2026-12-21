import QtQuick
import "../../services/media/AudioEndpointInventory.js" as AudioInventory

// Own only the explicit Sound selection and bounded native writes. Node object
// identity (not numeric ID/name) protects against reused identities on reconnect.
QtObject {
    id: state
    required property var backend
    required property int sinkType
    required property int sourceType
    property var chosen: null
    property bool hardwareDetails: false
    property string message: ""
    readonly property bool connected: !!backend && backend.ready === true
    readonly property var endpoints: AudioInventory.endpoints(backend, sinkType, sourceType)
    readonly property var selected: endpoints.indexOf(chosen) >= 0 ? chosen : null
    readonly property var selectedAudio: selected && selected.ready ? selected.audio : null
    readonly property bool writable: !!selectedAudio && !hardwareDetails

    onEndpointsChanged: {
        if (chosen && endpoints.indexOf(chosen) < 0) {
            chosen = null;
            message = "Endpoint disconnected. Select another device.";
        }
    }

    function isEndpoint(node) {
        return AudioInventory.isEndpoint(node, sinkType, sourceType);
    }

    function isPlayback(node) {
        return !!node && node.type === sinkType;
    }

    function label(node) {
        return AudioInventory.label(node);
    }

    function choose(node) {
        if (hardwareDetails || endpoints.indexOf(node) < 0)
            return false;
        chosen = node;
        message = "";
        return true;
    }

    function canWrite(node) {
        return writable && node && node === selected && endpoints.indexOf(node) >= 0
            && node.ready && node.audio === selectedAudio;
    }

    function setPercent(node, percent) {
        if (!canWrite(node) || !Number.isFinite(percent) || percent < 0 || percent > 100)
            return false;
        node.audio.volume = percent / 100;
        return true;
    }

    function toggleMute(node) {
        if (!canWrite(node))
            return false;
        node.audio.muted = !node.audio.muted;
        return true;
    }

    function actualDefault(node) {
        return backend && node ? (isPlayback(node) ? backend.defaultAudioSink : backend.defaultAudioSource) : null;
    }

    function preferredDefault(node) {
        return backend && node ? (isPlayback(node) ? backend.preferredDefaultAudioSink : backend.preferredDefaultAudioSource) : null;
    }

    function makeDefault(node) {
        if (!canWrite(node) || node === preferredDefault(node))
            return false;
        if (isPlayback(node))
            backend.preferredDefaultAudioSink = node;
        else
            backend.preferredDefaultAudioSource = node;
        message = "Default preference requested. Check the active default below.";
        return true;
    }
}
