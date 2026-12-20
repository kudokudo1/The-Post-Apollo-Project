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
    // Regions are measured in the native client, never a full-output layer.
    property rect accessoryInput: Qt.rect(0,0,0,0)
    property rect accessoryThroat: Qt.rect(0,0,0,0)
    readonly property int faceTop: upperBand
    readonly property alias accessoryHost: accessories
    implicitHeight: Math.max(1,panelHeight) + nameplateHeight + upperBand + lowerBand
    property var body: null
    property int shapeEpoch: 0
    title: moduleName + " | Post Apollo" + (screen?.name ? " / " + screen.name : "")
    Connections {
        target: host
        function onVisibleChanged() { host.shapeEpoch++; if (!host.visible) host.body = null; }
        function onScreenChanged() { host.shapeEpoch++; host.body = null; }
    }
    function acceptPortTree(raw, epoch) {
        if (!visible || shapeEpoch !== epoch) return;
        const witness = SwayBody.read(raw, Quickshell.processId, title, implicitWidth, implicitHeight);
        body = witness ? nativeBodyFromWitness(witness) : null;
    }

    function hasExactOriginOn(output) {
        return !!body && !!output?.name && body.output === output.name
            && Number.isFinite(output.x) && Number.isFinite(output.y)
            && Number.isFinite(output.width) && Number.isFinite(output.height);
    }
    function pointOnOutput(p, output) {
        if (!p || !hasExactOriginOn(output)) return null;
        const x = body.x + p.x - output.x;
        const y = body.y - faceTop + p.y - output.y;
        return x >= 0 && y >= 0 && x < output.width && y < output.height ? Qt.point(x,y) : null;
    }

    nativeBodyFromWitness: witness => ({
        id:witness.id, output:witness.output, x:witness.x, y:witness.y + upperBand,
        width:witness.width, height:witness.height - upperBand - lowerBand
    })
    Binding { target: host.faceHost; property: "anchors.topMargin"; value: host.nameplateHeight + host.upperBand }
    Binding { target: host.faceHost; property: "anchors.bottomMargin"; value: host.lowerBand }
    color: "transparent"

    Item {
        id: accessories
        anchors.fill: parent
    }
    mask: Region {
        x: 0
        y: host.upperBand
        width: host.width
        height: host.panelHeight + host.nameplateHeight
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
