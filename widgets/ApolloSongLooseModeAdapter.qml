import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"

// One presentation for the workspace's one held receipt. It is not a cord
// and cannot publish routes. Closing the originating widget leaves it here.
PanelWindow {
    id: surface
    property var workOnOutput: null
    readonly property var receipt: ApolloSongInlineAdapterCustody.held
    readonly property var output: Quickshell.screens.find(s=>s.name===receipt?.pose?.output) ?? null
    readonly property bool workMode: !!output && workOnOutput?.(output)===true
    screen: output
    visible: !!receipt && !!output
    anchors { top:true; bottom:true; left:true; right:true }
    exclusionMode: ExclusionMode.Ignore
    focusable: false
    color: "transparent"
    property bool adapterDragging: false
    readonly property string layerTier: portable.layer
    property QtObject portable: MediaDeckPortableLayerState {
        eligible: !!surface.receipt
        workingMode: surface.workMode
        grabActive: surface.adapterDragging
        fallbackTier: "bottom"
        raiseOnAcquire: true
    }
    WlrLayershell.layer: layerTier === "overlay" ? WlrLayer.Overlay
        : layerTier === "top" ? WlrLayer.Top : WlrLayer.Bottom
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {
        x: Math.floor(grip.x); y: Math.floor(grip.y)
        width: surface.visible ? Math.ceil(grip.x+grip.width)-x : 0
        height: surface.visible ? Math.ceil(grip.y+grip.height)-y : 0
    }
    MediaDeckInlineMode {
        id: looseArt
        objectName: "apolloSongLooseInlineAdapter"
        fixedMount: surface.receipt ? {x:surface.receipt.pose.x,y:surface.receipt.pose.y,angle:0} : null
        route: null
        channelMode: surface.receipt?.mode ?? ""
        leadingMode: surface.receipt?.part.kind?.endsWith("-direction") ? "in" : "stereo"
        trailingMode: surface.receipt?.part.kind?.endsWith("-direction") ? "out" : "mono"
        leadingLabel: surface.receipt?.part.kind?.endsWith("-direction") ? "IN" : "ST"
        trailingLabel: surface.receipt?.part.kind?.endsWith("-direction") ? "OUT" : "MONO"
        interactive: false
    }
    MouseArea {
        id: grip
        objectName: "apolloSongLooseInlineAdapterGrip"
        x:looseArt.x; y:looseArt.y; width:looseArt.width; height:looseArt.height
        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        acceptedButtons: Qt.LeftButton
        property point before
        property point grabAt
        onPressed: mouse => {
            surface.adapterDragging=true;
            before=Qt.point(surface.receipt.pose.x,surface.receipt.pose.y);
            grabAt=mapToItem(surface.contentItem,mouse.x,mouse.y);
        }
        onPositionChanged: mouse => {
            if (!pressed || !surface.receipt || !surface.output) return;
            const at=mapToItem(surface.contentItem,mouse.x,mouse.y);
            const x=Math.max(width/2,Math.min(surface.output.width-width/2,before.x+at.x-grabAt.x));
            const y=Math.max(height/2,Math.min(surface.output.height-height/2,before.y+at.y-grabAt.y));
            ApolloSongInlineAdapterCustody.move({output:surface.output.name,x,y});
        }
        onReleased: mouse => {
            const at=mapToItem(surface.contentItem,mouse.x,mouse.y);
            if (surface.portable.allowsWorkDrop) ApolloSongInlineAdapterCustody.seatAt(surface.output?.name,at);
            surface.adapterDragging=false;
        }
        onCanceled: surface.adapterDragging=false
        Accessible.name: "Loose "+(surface.receipt?.part.kind ?? "")+" inline adapter"
        Accessible.description: "Drag to a matching free cord berth or click the matching berth to attach"
    }
}
