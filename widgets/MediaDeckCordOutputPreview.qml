import QtQuick
import Quickshell
import Quickshell.Wayland
import "MediaDeckCordGeometry.js" as Cord
import "MediaDeckCordOutputProjection.js" as OutputProjection

// A render-only continuation of an existing active drag. Its input region
// is empty, including over the copied plug; ownership never leaves the source.
PanelWindow {
    id: preview
    required property var sourceOutput
    required property var targetOutput
    required property var held
    required property var route
    required property Component art
    required property real connectorScale
    required property real artPivot
    required property real artAngleOffset
    required property bool cordsVisible
    required property int heldEnd
    readonly property var frame: OutputProjection.frame(sourceOutput,targetOutput)
    readonly property var crop: frame && route
        ? OutputProjection.clipped(Cord.bounds(route,5),frame) : null
    readonly property var tip: frame && held ? OutputProjection.pointAt(held.seat,frame) : null
    readonly property real headReach: held ? Math.hypot(held.sleeveLength,held.sleeveWidth) + 8 : 0
    readonly property bool headInFrame: tip && tip.x+headReach>0 && tip.y+headReach>0
        && tip.x-headReach<frame.width && tip.y-headReach<frame.height
    screen: targetOutput
    visible: !!held && !!frame && (headInFrame || (!!crop && crop.width > 0 && crop.height > 0))
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    focusable: false
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {}

    MediaDeckRubberLead {
        z: -1
        cordsVisible: preview.cordsVisible
        x: preview.crop && preview.frame ? preview.crop.x-preview.frame.x : 0
        y: preview.crop && preview.frame ? preview.crop.y-preview.frame.y : 0
        width: preview.crop?.width ?? 0
        height: preview.crop?.height ?? 0
        run: width>0 && height>0 ? Cord.svg(preview.route,preview.crop.x,preview.crop.y) : ""
        startScale: preview.connectorScale
        endScale: startScale
        heldEnd: preview.heldEnd
    }
    Loader {
        id: copiedHead
        readonly property real connectorScale: preview.connectorScale
        readonly property bool pinSeated: !!preview.held?.contacting
        readonly property bool gripPressed: true
        readonly property bool gripHovered: false
        readonly property bool mateInHand: false
        width: preview.held?.sleeveWidth ?? 0
        height: preview.held?.sleeveLength ?? 0
        x: (preview.tip?.x ?? 0)-width/2
        y: (preview.tip?.y ?? 0)-height*preview.artPivot
        active: preview.visible && preview.headInFrame
        transform: Rotation {
            origin.x: copiedHead.width/2
            origin.y: copiedHead.height*preview.artPivot
            angle: (preview.held?.drawAngle ?? 0)+preview.artAngleOffset
        }
        sourceComponent: preview.art
    }
}
