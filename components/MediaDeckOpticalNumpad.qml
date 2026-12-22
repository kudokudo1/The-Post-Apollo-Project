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
    readonly property var capMaterial: Object.assign(Colors.forestPlastic("post-apollo-black"),
        {deepIconCut: true})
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
        required property string legend
        required property real footprint
        width: 18
        height: width
        scale: footprint / width
        property string spokenLegend: legend
        available: legend !== "T"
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
        hoverBorderColor: Colors.yellow
        hoverContentGlowColor: Colors.yellow
        hoverSoftGlowColor: Colors.yellow
        keyboardSelectedForegroundColor: Colors.yellow
        keyboardSelectedBorderColor: Colors.yellow
        keyboardSelectedContentGlowColor: Colors.yellow
        keyboardSelectedSoftGlowColor: Colors.yellow
        pressedForegroundColor: Colors.magenta
        selectedForegroundColor: Colors.magenta
        contentGlowEnabled: false
        Accessible.role: available ? Accessible.Button : Accessible.StaticText
        Accessible.name: spokenLegend
        Accessible.onPressAction: if (interactive) triggered(null)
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
        readonly property real capHeight: (pad.height-(pad.mounted ? 24 : 65))/4
        Repeater {
            model: Entry.keys
            delegate: Item {
                id: cell
                required property string modelData
                width: grid.capWidth
                height: grid.capHeight
                Cap {
                    objectName: "mediaDeckOpticalNumpadKey" + legend
                    anchors.centerIn: parent
                    footprint: Math.min(cell.width,cell.height)
                    legend: cell.modelData === "" ? "T" : cell.modelData === "0" ? "O" : cell.modelData
                    spokenLegend: cell.modelData === "" ? "T, unassigned"
                        : cell.modelData === "0" ? "Zero" : cell.modelData === "C" ? "Clear number" : legend
                    onTriggered: pad.input(cell.modelData)
                }
            }
        }
    }
    Item {
        id: enterRow
        x: grid.x; y: grid.y+grid.height+(pad.mounted ? 2 : 4)
        width: pad.width-2*x
        height: pad.mounted ? 11 : 20
        Cap {
            objectName: "mediaDeckOpticalNumpadEnter"
            anchors.verticalCenter: parent.verticalCenter
            x: parent.width - (footprint + width)/2
            footprint: Math.min(grid.capWidth, parent.height)
            legend: "↵"
            spokenLegend: "Enter number"
            onTriggered: pad.submit()
        }
        Text {
            anchors { left: parent.left; right: parent.right; rightMargin: Math.min(grid.capWidth,enterRow.height)+2 }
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
