import QtQuick
import "Px9NumericEntry.js" as Entry

// A verified cue owner is optional. Without one the physical pad only
// buffers digits; it never starts, seeks, or loads a disc.
Rectangle {
    id: pad
    objectName: "mediaDeckOpticalNumpad"
    implicitWidth: 100
    implicitHeight: 150
    color: "#141119"
    border.color: "#615569"
    radius: 3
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
    component Cap: Rectangle {
        required property string legend
        property string spokenLegend: legend==="C" ? "Clear number" : legend
        property bool active: legend!==""
        signal activate
        radius: 2
        border.color: "#695c71"
        color: "#201b25"
        Rectangle {
            anchors.fill: parent
            anchors.leftMargin: 2; anchors.rightMargin: 2
            anchors.topMargin: 2; anchors.bottomMargin: 3
            radius: 1
            gradient: Gradient {
                GradientStop { position: 0; color: keyHit.pressed ? "#211c25" : "#3c3342" }
                GradientStop { position: 1; color: "#100d15" }
            }
        }
        Text {
            anchors.centerIn: parent
            text: parent.legend
            color: "#e7dfe8"
            font.pixelSize: pad.mounted ? Math.min(10,Math.max(7,parent.height-2)) : 10
            font.bold: true
        }
        MouseArea {
            id: keyHit
            anchors.fill: parent
            enabled: parent.active
            Accessible.role: Accessible.Button
            Accessible.name: parent.spokenLegend
            Accessible.onPressAction: if (enabled) parent.activate()
            onClicked: parent.activate()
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
        readonly property real capHeight: (pad.height-(pad.mounted ? 24 : 65))/4
        Repeater {
            model: Entry.keys
            delegate: Cap {
                required property string modelData
                width: grid.capWidth
                height: grid.capHeight
                legend: modelData
                // Reference T intentionally remains unassigned, without a label.
                onActivate: pad.input(legend)
            }
        }
    }
    Cap {
        x: grid.x; y: grid.y+grid.height+(pad.mounted ? 2 : 4)
        width: pad.width-2*x
        height: pad.mounted ? 11 : 20
        legend: pad.mounted && pad.feedback ? (pad.digits ? "NO CUE" : "NUMBER?")
            : pad.mounted && pad.digits ? pad.digits+" ↵" : "ENTER"
        spokenLegend: pad.feedback || "Enter number"
        onActivate: pad.submit()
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
