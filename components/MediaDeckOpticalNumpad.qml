import QtQuick
import "Px9NumericEntry.js" as Entry

// Standalone PX-9 hardware prototype. A verified cue owner is optional;
// without one the pad remains a truthful reference, not a DVD navigator.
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
    property bool cueAvailable: false
    signal cueRequested(int index)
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
            font.pixelSize: 10
            font.bold: true
        }
        MouseArea {
            id: keyHit
            anchors.fill: parent
            enabled: parent.active
            Accessible.role: Accessible.Button
            Accessible.name: parent.legend==="C" ? "Clear number" : parent.legend
            Accessible.onPressAction: if (enabled) parent.activate()
            onClicked: parent.activate()
        }
    }
    Text {
        id: display
        x: 6; y: 4; width: parent.width-12; height: 17
        text: pad.digits || "—"
        horizontalAlignment: Text.AlignRight
        font.pixelSize: 13; color: "#b9e3ea"
    }
    Grid {
        id: grid
        x: 5; y: display.y+display.height+2
        columns: 3; spacing: 3
        readonly property real capWidth: (pad.width-16)/3
        readonly property real capHeight: (pad.height-65)/4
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
        x: 5; y: grid.y+grid.height+4
        width: pad.width-10; height: 20
        legend: "ENTER"
        onActivate: pad.submit()
    }
    Text {
        x: 5; y: pad.height-14; width: pad.width-10
        elide: Text.ElideRight
        text: pad.feedback
        color: "#e8b796"
        font.pixelSize: 7
        Accessible.name: text
    }
}
