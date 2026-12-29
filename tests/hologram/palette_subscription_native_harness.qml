import QtQuick
import "../../components" as Shared
import "../../services/hologram" as Hologram

Window {
    id: scene
    width: 480
    height: 240
    visible: true
    color: Shared.Colors.dark
    property int clicks: 0
    property bool instrumentSelected: false
    property alias subscription: selectedPalette
    // The test connects the native Qt QProcess owner bridge; no binding to
    // external process state is invented and no global singleton is changed.
    Hologram.PaletteSubscriptionCandidate {
        id: selectedPalette
        objectName: "paletteSubscription"
        onResolveRequested: requestId => nativeResolveBridge.readSelected(requestId)
    }
    Connections {
        target: nativeResolveBridge
        function onOwnerReply(requestId, raw) { selectedPalette.receiveSelected(requestId, raw) }
    }
    function showPreview(raw) { return selectedPalette.previewDraft(JSON.parse(raw)); }
    Shared.SurfaceFrame {
        objectName: "realSurface"
        x: 15; y: 15; width: 190; height: 120
        borderWidth: 2
        borderColor: selectedPalette.color("cyan")
        fillColor: Shared.Colors.black
    }
    Shared.ActionButton {
        objectName: "realAction"
        x: 230; y: 15; width: 150; height: 75
        label: "ACTION"
        // Bind only the established idle ink. Press, hover, selected, keyboard
        // and destructive semantics stay with the actual component.
        idleBorderColor: selectedPalette.color("cyan")
        idleForegroundColor: selectedPalette.color("cyan")
        selected: scene.instrumentSelected
        onLeftClicked: { scene.clicks++; scene.instrumentSelected = !scene.instrumentSelected }
    }
    Shared.SurfaceFrame {
        objectName: "unsubscribedSurface"
        x: 15; y: 150; width: 190; height: 70
        borderWidth: 2
    }
    Shared.SurfaceFrame {
        objectName: "previewSurface"
        x: 230; y: 150; width: 150; height: 70
        borderWidth: 2
        borderColor: selectedPalette.previewColor("cyan")
        visible: selectedPalette.hasPreview
    }
}
