import QtQuick
import Quickshell.Services.Pipewire
import "../../components"
import "../../services/media/HifiSetupPolicy.js" as OutputPolicy

Column {
    id: controls
    property var owner: null
    property bool outputOpen: false
    property var candidate: null
    property string candidateKey: ""
    readonly property var inventory: outputOpen && visible
        ? Pipewire.nodes.values.filter(n => n && n.type === PwNodeType.AudioSink && !n.isStream)
        : []
    readonly property var outputOptions: inventory.filter(n => OutputPolicy.outputTuple(n) !== null)
    readonly property bool usableChoice: {
        if (!candidate || !outputOptions.includes(candidate)) return false;
        const tuple = OutputPolicy.outputTuple(candidate);
        return !!tuple && tuple.name + ":" + tuple.serial === candidateKey;
    }
    spacing: 2
    onVisibleChanged: if (!visible) outputOpen = false
    onOutputOpenChanged: {
        candidate = null;
        candidateKey = "";
    }

    PwObjectTracker { objects: controls.inventory }

    Row {
        width: parent.width
        spacing: 4
        ActionButton {
            objectName: "weather-radio-output-mode"
            width: 112; height: 24; labelPixelSize: 10
            label: controls.owner?.separate ? "SEPARATE OUT" : "SHARED OUT"
            selected: controls.outputOpen
            onClicked: controls.outputOpen = !controls.outputOpen
        }
        GohuText {
            width: Math.max(0, parent.width - 120); height: 24
            text: controls.owner?.separate
                ? (controls.owner.errorText || controls.owner.wxPatchStatus || controls.owner.phase.toUpperCase())
                : "WEATHER RADIO // SHARED"
            font.pixelSize: 10
            color: Colors.cyan
            elide: Text.ElideRight
        }
    }
    Row {
        width: parent.width
        visible: controls.outputOpen
        height: visible ? 24 : 0
        spacing: 4
        ActionButton {
            objectName: "weather-radio-pick-output"
            width: Math.max(100, parent.width - 124); height: 24; labelPixelSize: 10
            label: !controls.outputOptions.length ? "NO VERIFIED OUTPUT"
                   : controls.usableChoice ? (controls.candidate.description || controls.candidate.name)
                   : "PICK OUTPUT"
            available: controls.outputOptions.length > 0
            onClicked: {
                const options = controls.outputOptions;
                const n = options[(options.indexOf(controls.candidate) + 1) % options.length];
                const tuple = OutputPolicy.outputTuple(n);
                controls.candidate = tuple ? n : null;
                controls.candidateKey = tuple ? tuple.name + ":" + tuple.serial : "";
            }
        }
        ActionButton {
            objectName: "weather-radio-start-separate"
            width: 120; height: 24; labelPixelSize: 10
            label: "START SEPARATE"
            available: controls.usableChoice && !!controls.owner && !controls.owner.busy
                       && controls.owner.phase !== "ready"
            onClicked: if (controls.usableChoice && controls.owner.start(controls.candidate))
                           controls.outputOpen = false
        }
    }
    ActionButton {
        objectName: "weather-radio-start-px6-wx"
        width: parent.width; height: visible ? 24 : 0; labelPixelSize: 10
        visible: controls.outputOpen && !!controls.owner?.canStartWxPatch
        available: visible
        label: "START WX PATCH // USE PX-6 SPEAKER"
        onClicked: if (controls.owner.startWxPatch()) controls.outputOpen = false
    }
    ActionButton {
        width: parent.width; height: visible ? 24 : 0; labelPixelSize: 10
        visible: controls.outputOpen && !!controls.owner
                 && (controls.owner.separate || controls.owner.ready)
        available: !controls.owner?.busy
        label: controls.owner?.separate ? "USE SHARED // LEAVE SEPARATE PLAYBACK AS IS"
                                       : "USE EXISTING SEPARATE OWNER"
        onClicked: {
            const ok = controls.owner.separate ? controls.owner.useShared() : controls.owner.useSeparate();
            if (ok) controls.outputOpen = false;
        }
    }
    Row {
        width: parent.width
        visible: controls.owner?.ready === true && controls.owner.separate
        height: visible ? 24 : 0
        ActionButton {
            width: 28; height: 24; label: "-";
            available: !!controls.owner?.gain?.epoch && !controls.owner.busy
            onClicked: controls.owner.setGain(Math.max(0, controls.owner.gain.percent - 5))
        }
        GohuText {
            width: 82; height: 24; font.pixelSize: 10; color: Colors.cyan
            text: typeof controls.owner?.gain?.percent === "number"
                ? "VOL " + controls.owner.gain.percent + "%" : "VOL --"
        }
        ActionButton {
            width: 28; height: 24; label: "+";
            available: !!controls.owner?.gain?.epoch && !controls.owner.busy
            onClicked: controls.owner.setGain(Math.min(100, controls.owner.gain.percent + 5))
        }
    }
}
