import QtQuick
import Quickshell
import "MediaDeckPxSwayBody.js" as SwayBody

// A native sidecar still owns just one instance of its physical hardware.
// Coordinates are taken from the matched Sway client, not QQuickWindow x/y,
// which are not compositor-global for xdg-toplevels.
MediaDeckPxNativeDetachWindow {
    id: host
    property int upperBand: 0
    property int lowerBand: 0
    property int leftBand: 0
    property int rightBand: 0
    property var extraInput: []
    // Regions are measured in the native client, never a full-output layer.
    property rect accessoryInput: Qt.rect(0,0,0,0)
    property rect accessoryThroat: Qt.rect(0,0,0,0)
    readonly property int faceTop: upperBand
    readonly property alias accessoryHost: accessories
    readonly property alias shadowHost: backdrop
    implicitWidth: Math.max(1,panelWidth) + leftBand + rightBand
    implicitHeight: Math.max(1,panelHeight) + nameplateHeight + upperBand + lowerBand
    property var body: null
    property int shapeEpoch: 0
    property double lastBodyWitnessAt: 0
    nativeStartBody: () => body && Date.now() - lastBodyWitnessAt < 450 ? body : null
    title: moduleName + " | Post Apollo" + (screen?.name ? " / " + screen.name : "")
    Connections {
        target: host
        function onVisibleChanged() { host.shapeEpoch++; if (!host.visible) host.body = null; }
        function onScreenChanged() { host.shapeEpoch++; host.body = null; }
    }
    function acceptPortTree(raw, epoch) {
        if (!visible || shapeEpoch !== epoch) return;
        const witness = SwayBody.read(raw, Quickshell.processId, title, implicitWidth, implicitHeight);
        const next = witness ? nativeBodyFromWitness(witness) : null;
        lastBodyWitnessAt = next ? Date.now() : 0;
        // A quiet compositor sample must not invalidate every socket/cord.
        if (body?.id !== next?.id || body?.output !== next?.output
                || body?.x !== next?.x || body?.y !== next?.y
                || body?.width !== next?.width || body?.height !== next?.height)
            body = next;
    }

    function hasExactOriginOn(output) {
        return !!body && !!output?.name && body.output === output.name
            && Number.isFinite(output.x) && Number.isFinite(output.y)
            && Number.isFinite(output.width) && Number.isFinite(output.height);
    }
    function pointOnOutput(p, output) {
        if (!p || !hasExactOriginOn(output)) return null;
        const x = body.x - leftBand + p.x - output.x;
        const y = body.y - faceTop + p.y - output.y;
        return x >= 0 && y >= 0 && x < output.width && y < output.height ? Qt.point(x,y) : null;
    }

    nativeBodyFromWitness: witness => ({
        id:witness.id, output:witness.output, x:witness.x + leftBand, y:witness.y + upperBand,
        width:witness.width - leftBand - rightBand, height:witness.height - upperBand - lowerBand
    })
    acceptStagedWitness: witness => {
        host.lastBodyWitnessAt = Date.now();
        host.body = host.nativeBodyFromWitness(witness);
    }
    stagedBufferAtDock: viewport => {
        const x = Math.round(dockSeat.x-leftBand), y = Math.round(dockSeat.y-faceTop);
        // Reject unsuitable outputs instead of making up a new placement.
        if (dockSeat.width !== panelWidth || dockSeat.height !== panelHeight
                || x < viewport.x || y < viewport.y
                || x+implicitWidth > viewport.x+viewport.width
                || y+implicitHeight > viewport.y+viewport.height) return null;
        return Qt.point(x,y);
    }
    readonly property rect dockGrip: Qt.rect(moveGrip.x-leftBand,moveGrip.y-upperBand,
        moveGrip.width,moveGrip.height)
    Binding { target: host.faceHost; property: "anchors.leftMargin"; value: host.leftBand }
    Binding { target: host.faceHost; property: "anchors.rightMargin"; value: host.rightBand }
    Binding { target: host.faceHost; property: "anchors.topMargin"; value: host.nameplateHeight + host.upperBand }
    Binding { target: host.faceHost; property: "anchors.bottomMargin"; value: host.lowerBand }
    color: "transparent"

    // Native casts live under the physical face and outside its input mask.
    Item {
        id: backdrop
        parent: host.faceHost.parent
        anchors.fill: parent
        z: -1
    }
    Item {
        id: accessories
        anchors.fill: parent
        readonly property bool paintingNativeMove: host.nativeDockTracking
        readonly property Item nativeFrameOwner: host
    }
    component ExtraInputRegion: Region {
        required property int index
        readonly property rect limits: host.extraInput[index] ?? Qt.rect(0,0,0,0)
        x: limits.x
        y: limits.y
        width: limits.width
        height: limits.height
        intersection: Intersection.Combine
    }
    readonly property Region stagedMask: Region {}
    mask: stagedDockMap ? stagedMask : hardwareMask
    readonly property Region hardwareMask: Region {
        MediaDeckChamferInputRegion {
            face: Qt.rect(host.leftBand, host.upperBand, host.panelWidth,
                host.panelHeight + host.nameplateHeight)
            corner: host.moduleName === "Hi-Fi Context Tray" ? 9 : 10
            present: true
        }
        ExtraInputRegion { index: 0 }
        ExtraInputRegion { index: 1 }
        ExtraInputRegion { index: 2 }
        ExtraInputRegion { index: 3 }
        ExtraInputRegion { index: 4 }
        ExtraInputRegion { index: 5 }
        ExtraInputRegion { index: 6 }
        Region {
            x: host.accessoryInput.x
            y: host.accessoryInput.y
            width: host.accessoryInput.width
            height: host.accessoryInput.height
            intersection: Intersection.Combine
        }
        Region {
            x: host.accessoryThroat.x
            y: host.accessoryThroat.y
            width: host.accessoryThroat.width
            height: host.accessoryThroat.height
            intersection: Intersection.Combine
        }
    }
}
