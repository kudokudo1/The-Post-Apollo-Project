import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"

// One passive, session-only desktop object. The source is only a reference:
// no FileView, playback action, file operation, or export is attached to it.
PanelWindow {
    id: layer
    objectName: "mediaDeckEjectedTakeDisc"
    property var disc: null
    property var output: null
    property var parkedOutput: null
    screen: parkedOutput
    visible: !!disc && !!parkedOutput
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    focusable: false
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    property bool inDiscTransfer: false
    signal discMoved(var disc, point pointer)
    signal discReleased(var disc, point pointer)
    function retireExact(expected) {
        if (disc === expected) disc = null;
        inDiscTransfer = false;
    }

    function launch(kind, ref, artwork, number, caption, exitPoint, requestedDiameter, identity = "") {
        if (!output || !exitPoint || discGrip.pressed || inDiscTransfer
                || ![exitPoint.x,exitPoint.y,requestedDiameter].every(Number.isFinite)
                || !["take","mini-cdr","data-cdr"].includes(kind)
                || (kind === "take" && !/^file:\/\/\/[^?#\u0000-\u001f]+\.wav$/i.test(ref)))
            return false;
        const d = requestedDiameter;
        // Keep the physical disc intact near the desktop edge; move it
        // inward rather than resizing it on the way to another spindle.
        if (d < 32 || d > output.width - 16 || d > output.height - 16) return false;
        const x = Math.round(Math.max(4,Math.min(output.width-d-4,exitPoint.x-d/2)));
        const y = Math.max(4,Math.min(output.height - d - 4,Math.round(exitPoint.y + 2)));
        const available = Math.max(0,output.height - y - 4);
        discFall.stop();
        parkedOutput = output;
        disc = Object.freeze({kind, ref:kind === "take" ? ref : "", artwork, number, caption, identity});
        token.width = d;
        token.x = x;
        token.y = y - Math.min(10,d*.12);
        discFall.from = token.y;
        discFall.to = Math.min(output.height-d-4,y+Math.min(22,(available-d)*.7));
        discFall.start();
        return true;
    }

    NumberAnimation {
        id: discFall
        target: token; property: "y"; duration: 195
        easing.type: Easing.OutCubic
    }

    // A banded approximation of a circle keeps transparent corners and
    // everything else click-through, without reserving the screen.
    component DiscInputBand: Region {
        required property real topFraction
        required property real bottomFraction
        readonly property real inner: Math.max(Math.abs(topFraction-.5),Math.abs(bottomFraction-.5))
        readonly property real half: Math.sqrt(Math.max(0,.25-inner*inner))
        x: Math.ceil(token.x + token.width*(.5-half))
        y: Math.ceil(token.y + token.width*topFraction)
        width: layer.visible && (!layer.inDiscTransfer || discGrip.pressed) ? Math.floor(token.width*(2*half)) : 0
        height: layer.visible && (!layer.inDiscTransfer || discGrip.pressed) ? Math.ceil(token.width*(bottomFraction-topFraction))+1 : 0
        intersection: Intersection.Combine
    }
    mask: Region {
        DiscInputBand { topFraction: .025; bottomFraction: .16 }
        DiscInputBand { topFraction: .16; bottomFraction: .31 }
        DiscInputBand { topFraction: .31; bottomFraction: .5 }
        DiscInputBand { topFraction: .5; bottomFraction: .69 }
        DiscInputBand { topFraction: .69; bottomFraction: .84 }
        DiscInputBand { topFraction: .84; bottomFraction: .975 }
    }

    Item {
        id: token
        objectName: "mediaDeckDesktopTakeToken"
        width: 0
        height: width
        opacity: layer.inDiscTransfer ? 0 : 1
        MediaDiscUndersideLip {
            objectName: "mediaDeckDesktopTakeUnderside"
            anchors.fill: parent
            edgeColor: layer.disc?.kind === "data-cdr" ? "#3f354a" : "#30383b"
        }
        Image {
            objectName: "mediaDeckDesktopTakeArtwork"
            readonly property int printPixels: layer.disc?.kind === "take" ? 480
                : layer.disc?.kind === "data-cdr" ? 360 : 300
            anchors.fill: parent
            source: layer.disc?.artwork ?? ""
            fillMode: Image.PreserveAspectFit
            // Use the same detailed SVG raster budgets as the PX-7 annulus.
            // The raster stays fixed during the fall and pointer drag.
            sourceSize: Qt.size(printPixels,printPixels)
            smooth: true
            mipmap: true
        }
        Text {
            objectName: "mediaDeckDesktopTakePrint"
            visible: layer.disc?.kind === "take"
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height * (.5 + 25 / 81) - baselineOffset
            text: "Take " + String(layer.disc?.number ?? 0).padStart(2,"0")
            color: "#303d3d"
            font.family: "serif"
            font.italic: true
            font.pixelSize: Math.max(7,Math.round(parent.width*.089))
        }
        MouseArea {
            id: discGrip
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            drag.target: token
            drag.axis: Drag.XAndYAxis
            drag.minimumX: 0
            drag.maximumX: Math.max(0,layer.width-token.width)
            drag.minimumY: 0
            drag.maximumY: Math.max(0,layer.height-token.height)
            hoverEnabled: true
            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            Accessible.name: layer.disc?.caption || "Ejected recording disc"
            onPressed: discFall.stop()
            onPositionChanged: mouse => {
                if (pressedButtons & Qt.LeftButton)
                    layer.discMoved(layer.disc,mapToItem(layer.contentItem,mouse.x,mouse.y));
            }
            onReleased: mouse => {
                if (mouse.button === Qt.LeftButton)
                    layer.discReleased(layer.disc,mapToItem(layer.contentItem,mouse.x,mouse.y));
            }
            onCanceled: layer.discReleased(layer.disc,Qt.point(-10000,-10000))
            onClicked: mouse => { if (mouse.button === Qt.RightButton) layer.disc = null; }
        }
    }
}
