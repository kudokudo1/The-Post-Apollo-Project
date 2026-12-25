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
    required property bool cordsVisible
    required property int heldEnd
    property bool sameOutputHeadOverlay: false
    property color rubberEdge: "#16051F"
    property color rubberLight: "#432354"
    property var rubberRoundJacket: null
    readonly property var frame: sameOutputHeadOverlay && sourceOutput && sourceOutput === targetOutput
        ? {x:0,y:0,width:sourceOutput.width,height:sourceOutput.height}
        : OutputProjection.frame(sourceOutput,targetOutput)
    readonly property var crop: frame && route
        ? OutputProjection.clipped(Cord.bounds(route,5),frame) : null
    readonly property var headFrame: held?.presentedHeadFrame ?? null
    readonly property var tip: frame && headFrame ? OutputProjection.pointAt(headFrame.front,frame) : null
    readonly property real headReach: headFrame ? Math.hypot(headFrame.length,headFrame.span) + 8 : 0
    readonly property bool headInFrame: tip && tip.x+headReach>0 && tip.y+headReach>0
        && tip.x-headReach<frame.width && tip.y-headReach<frame.height
    screen: targetOutput
    visible: !!held && !!frame && (headInFrame || (!!crop && crop.width > 0 && crop.height > 0))
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    focusable: false
    color: "transparent"
    // Let the compositor put true fullscreen above cord paint and input.
    WlrLayershell.layer: sameOutputHeadOverlay ? WlrLayer.Overlay : WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {}

    MediaDeckRubberLead {
        z: -1
        cordRubberEdge:preview.rubberEdge
        cordRubberLight:preview.rubberLight
        cordRoundJacket:preview.rubberRoundJacket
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
    MediaDeckApolloSongHead {
        frame: preview.headFrame
        localOrigin: Qt.point(preview.frame?.x ?? 0, preview.frame?.y ?? 0)
        pinSeated: !!preview.headFrame?.seated
        gripPressed: true
        active: preview.visible && preview.headInFrame
        sourceComponent: preview.art
    }
}
