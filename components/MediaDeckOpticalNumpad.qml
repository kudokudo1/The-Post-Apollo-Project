import QtQuick
import "Px9NumericEntry.js" as Entry

// A verified cue owner is optional. Without one the physical pad only
// buffers digits; it never starts, seeks, or loads a disc.
Item {
    id: pad
    objectName: "mediaDeckOpticalNumpad"
    implicitWidth: 100
    implicitHeight: 150
    property string digits: ""
    property string feedback: ""
    property bool mounted: false
    property real enterDrop: 0
    property real gridBaseHeight: height
    readonly property real enterBaseY: grid.y+grid.height+(mounted ? 2 : 4)
    readonly property real enterHeight: mounted ? grid.capHeight*grid.enterRatio : 20
    readonly property real physicalDigitSize: Math.min(grid.capWidth,grid.capHeight)
    property bool cueAvailable: false
    signal cueRequested(int index)
    onFeedbackChanged: if (mounted && feedback) feedbackIdle.restart()
    Timer {
        id: feedbackIdle
        interval: 2800
        onTriggered: pad.feedback=""
    }
    // Keep the M badge's molded shape and individual sockets, but finish
    // the keypad in the shared Post Apollo Black plastic.
    property var originalMaterial: Colors.forestPlastic("post-apollo-black")
    property color capAlloy: Colors.black
    readonly property var capMaterial: Colors.hifiBrushedKeyMaterial(originalMaterial,capAlloy)
    readonly property real columnSpread: mounted ? Math.max(0,Math.min(3,grid.x-1)) : 0
    function input(key) {
        digits=Entry.press(digits,key);
        feedback="";
    }
    function submit() {
        const index=Entry.value(digits);
        if (index===null) { feedback="ENTER A NUMBER"; return; }
        if (!cueAvailable) { feedback="NO NUMBERED CUE SOURCE"; return; }
        cueRequested(index);
    }
    component Cap: ActionButton {
        id: keyCap
        required property string legend
        required property real footprint
        width: 18
        height: width
        scale: footprint / width
        property string spokenLegend: legend
        available: true // T is a physical key, with no assigned numeric command.
        acceptedButtons: Qt.LeftButton
        label: legend
        labelPixelSize: Math.max(6, Math.round(width * .55))
        contentPadding: 0
        plasticMaterial: pad.capMaterial
        raisedUnavailableMoldedCap: true
        moldedStateRimOnly: true
        accentColor: Colors.cyan
        idleFillColor: pad.capMaterial.base
        idleBorderColor: pad.capMaterial.edge
        idleForegroundColor: Colors.cyan
        hoverForegroundColor: Colors.yellow
        hoverBorderColor: pad.capMaterial.edge
        hoverContentGlowColor: Colors.yellow
        keyboardSelectedForegroundColor: Colors.yellow
        keyboardSelectedBorderColor: pad.capMaterial.edge
        keyboardSelectedContentGlowColor: Colors.yellow
        pressedBorderColor: pad.capMaterial.edge
        pressedForegroundColor: Colors.magenta
        selectedForegroundColor: Colors.magenta
        contentGlowEnabled: true
        contentGlowRadius: 2
        contentGlowSamples: 5
        trackLabelGlowLocally: true

        Accessible.role: available ? Accessible.Button : Accessible.StaticText
        Accessible.name: spokenLegend
        Accessible.onPressAction: if (interactive) triggered(null)
    }
    // Separate from the cap's clipped artwork: only the socket below it
    // catches light, and the color follows the etched legend.
    component SocketLight: Rectangle {
        required property ActionButton keyCap
        objectName: "opticalKeyUnderglow"
        z: 1
        x: keyCap.x + (keyCap.width - width) / 2
        y: keyCap.y + keyCap.height / 2
            + (keyCap.plasticFaceTop + keyCap.artworkFaceHeight - keyCap.height / 2) * keyCap.scale
        width: Math.max(0, (keyCap.artworkFaceWidth - 2) * keyCap.scale)
        height: 3
        radius: 1
        visible: keyCap.available
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.alpha(keyCap.contentGlowColor, keyCap.hovered || keyCap.pressed ? .8 : .58) }
            GradientStop { position: 0.5; color: Qt.alpha(keyCap.contentGlowColor, keyCap.hovered || keyCap.pressed ? .39 : .26) }
            GradientStop { position: 1.0; color: Qt.alpha(keyCap.contentGlowColor, 0) }
        }
    }
    Text {
        id: display
        visible: !pad.mounted
        x: 6; y: 4; width: parent.width-12; height: 17
        text: pad.digits || "—"
        horizontalAlignment: Text.AlignRight
        font.pixelSize: 13; color: "#b9e3ea"
    }
    Grid {
        id: grid
        x: pad.mounted ? 4 : 5
        y: pad.mounted ? 4 : display.y+display.height+2
        columns: 3; spacing: pad.mounted ? 2 : 3
        readonly property real capWidth: (pad.width-2*x-2*spacing)/3
        readonly property real enterRatio: 1.20 + .40 * Math.max(0,Math.min(1,(pad.gridBaseHeight-62)/64))
        readonly property real capHeight: pad.mounted
            ? Math.min(capWidth, (pad.gridBaseHeight-16)/(4+enterRatio)) : (pad.height-65)/4
        Repeater {
            model: Entry.keys
            delegate: Item {
                id: cell
                required property string modelData
                required property int index
                width: grid.capWidth
                height: grid.capHeight
                Cap {
                    id: gridCap
                    objectName: "mediaDeckOpticalNumpadKey" + legend
                    anchors.centerIn: parent
                    anchors.horizontalCenterOffset: -pad.columnSpread*(2-cell.index%3)/2
                    footprint: Math.min(cell.width,cell.height)
                    legend: cell.modelData === "" ? "T" : cell.modelData === "0" ? "O" : cell.modelData
                    spokenLegend: cell.modelData === "" ? "T, unassigned"
                        : cell.modelData === "0" ? "Zero" : cell.modelData === "C" ? "Clear number" : legend
                    onTriggered: if (cell.modelData !== "") pad.input(cell.modelData)
                }
                SocketLight { keyCap: gridCap }
            }
        }
    }
    Item {
        id: enterRow
        x: grid.x; y: pad.enterBaseY+(pad.mounted ? pad.enterDrop : 0)
        width: pad.width-2*x
        height: pad.enterHeight
        Cap {
            id: enterCap
            objectName: "mediaDeckOpticalNumpadEnter"
            anchors.verticalCenter: parent.verticalCenter
            // T-aligned left edge; extend the face by the neighboring gap.
            // Override the square-key dimensions here only.
            readonly property real digitSize: Math.min(grid.capWidth,grid.capHeight)
            readonly property real enterWidth: Math.min(parent.width*.58, digitSize*1.85 + grid.spacing)
            width: 18 * enterWidth / Math.max(1,footprint)
            height: 18
            scale: footprint / 18
            x: (grid.capWidth-digitSize)/2 + (enterWidth-width)/2-pad.columnSpread
            footprint: parent.height
            legend: "↵"
            spokenLegend: "Enter number"
            onTriggered: pad.submit()
        }
        SocketLight { keyCap: enterCap }
        Text {
            anchors { left: parent.left; right: parent.right; leftMargin: (grid.capWidth-enterCap.digitSize)/2 + enterCap.enterWidth + 4 }
            height: parent.height
            visible: pad.mounted
            text: pad.feedback ? (pad.digits ? "NO CUE" : "NUMBER?") : pad.digits || "—"
            font.pixelSize: 9
            maximumLineCount: 1
            minimumPixelSize: 5
            fontSizeMode: Text.HorizontalFit
            verticalAlignment: Text.AlignVCenter
            color: pad.feedback ? "#e8b796" : "#b9e3ea"
            Accessible.name: pad.feedback || text
        }
    }
    Text {
        visible: !pad.mounted
        x: 5; y: pad.height-14; width: pad.width-10
        elide: Text.ElideRight
        text: pad.feedback
        color: "#e8b796"
        font.pixelSize: 7
        Accessible.name: text
    }
}
