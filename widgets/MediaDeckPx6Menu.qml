import QtQuick
import "../components"

// The panel owns navigation only. Meter display preferences live with
// the deck and never change a PipeWire node, stream, or mixer gain.
Item {
    id: menu
    objectName: "mediaDeckPx6SystemMenu"
    required property bool ready
    required property int rangeFloor
    required property int brightness
    signal rangeEdited(int value)
    signal brightnessEdited(int value)
    property string page: "home"
    property int meterIndex: 0
    property int draftIndex: 0
    property real rotationCarry: 0
    readonly property var floors: [-54, -42, -30, -24]
    readonly property var levels: [35, 65, 100]
    readonly property var meterRows: ["RANGE", "BRIGHT", "SOURCE"]
    visible: ready && page !== "home"
    z: 3
    clip: true

    onReadyChanged: if (!ready) reset()
    function reset() {
        page = "home";
        meterIndex = 0;
        draftIndex = 0;
        rotationCarry = 0;
    }
    function openSystem() {
        if (!ready) return;
        meterIndex = 0;
        rotationCarry = 0;
        page = "system";
    }
    function back() {
        if (!ready || page === "home") return;
        rotationCarry = 0;
        page = page === "range" || page === "brightness" || page === "source" ? "meter"
            : page === "meter" ? "system" : "home";
    }
    function select() {
        if (!ready || page === "home") return false;
        rotationCarry = 0;
        if (page === "system") { page = "meter"; return true; }
        if (page === "meter") {
            page = ["range", "brightness", "source"][meterIndex];
            if (page === "range") draftIndex = Math.max(0, floors.indexOf(rangeFloor));
            if (page === "brightness") draftIndex = Math.max(0, levels.indexOf(brightness));
            return true;
        }
        if (page === "range") rangeEdited(floors[draftIndex]);
        if (page === "brightness") brightnessEdited(levels[draftIndex]);
        page = "meter";
        return true;
    }
    function ringTurn(delta) {
        if (!ready || page === "home") return;
        // Accumulate the existing annular pointer rotation; a small click
        // wobble does not move a row or accidentally apply a setting.
        const step = 22;
        rotationCarry += delta;
        const turns = Math.trunc(rotationCarry / step);
        if (!turns) return;
        rotationCarry -= turns * step;
        function wrap(value, length) { return ((value % length) + length) % length; }
        if (page === "meter") meterIndex = wrap(meterIndex + turns, meterRows.length);
        if (page === "range") draftIndex = wrap(draftIndex + turns, floors.length);
        if (page === "brightness") draftIndex = wrap(draftIndex + turns, levels.length);
    }

    Rectangle { anchors.fill: parent; color: "#160d20" }
    GohuText {
        objectName: "mediaDeckPx6SystemMenuTitle"
        x: 1
        y: 0
        width: parent.width - 2
        text: menu.page === "system" ? "SYSTEM" : menu.page === "meter" ? "METER"
            : menu.page === "range" ? "RANGE" : menu.page === "brightness" ? "BRIGHT" : "SOURCE"
        color: Colors.cyan
        font.pixelSize: menu.width < 42 ? 7 : 8
        elide: Text.ElideRight
    }
    Repeater {
        model: menu.page === "system" ? ["METER"]
            : menu.page === "meter" ? menu.meterRows
            : menu.page === "range" ? [menu.floors[menu.draftIndex] + " dB", "PUSH SAVE"]
            : menu.page === "brightness" ? [menu.levels[menu.draftIndex] + "%", "PUSH SAVE"]
            : menu.page === "source" ? ["AUTO", "FIXED TAP", "NO PRE/POST"] : []
        Item {
            id: row
            required property string modelData
            required property int index
            readonly property bool chosen: (menu.page === "system" && index === 0)
                || (menu.page === "meter" && index === menu.meterIndex)
                || ((menu.page === "range" || menu.page === "brightness") && index === 0)
            x: 0
            y: 11 + index * height
            width: menu.width
            height: Math.max(8, Math.min(12, Math.floor((menu.height - 13) / 4)))
            Rectangle {
                anchors.fill: parent
                visible: row.chosen
                color: "#3a2948"
                radius: 1
            }
            GohuText {
                x: 1
                width: parent.width - 2
                anchors.verticalCenter: parent.verticalCenter
                text: row.modelData
                color: row.chosen ? Colors.yellow : "#b5a1be"
                font.pixelSize: menu.width < 42 ? 6 : 7
                elide: Text.ElideRight
            }
        }
    }
    MouseArea {
        objectName: "mediaDeckPx6ScreenBack"
        anchors.fill: parent
        enabled: menu.visible
        acceptedButtons: Qt.RightButton
        onClicked: menu.back()
        Accessible.role: Accessible.Pane
        Accessible.name: "PX-6 " + menu.page + " menu"
        Accessible.description: "Right-click to go back one level. Turn Select to navigate, press it to choose."
    }
}
