import QtQuick
import "../components"
import "../components/MediaCassettePhysical.js" as Physical
import "../services/media/HifiSetupPolicy.js" as Policy

// Independent, read-only cassette seat. This has no route to Tape A's player.
Item {
    id: tape
    required property var material
    property real rearEdgeY: 10
    property bool insetFromLeft: false
    property real flatPaneWidth: 0
    property color ink: "#55CFCA"
    readonly property alias bay: mechanism
    readonly property string folder: mountedFolder
    readonly property bool seated: mountedFolder !== ""
    property string mountedFolder: ""
    property var physicalCassette: null
    signal ejectPhysicalCassette(var cassette)
    function seatPhysicalCassette(cassette) {
        if (!Physical.valid(cassette) || seated || pickerPending || !seatFolder(cassette.folder)) return false;
        physicalCassette = cassette;
        return true;
    }
    function releasePhysicalCassette(cassette) {
        if (physicalCassette !== cassette) return false;
        physicalCassette = null;
        mountedFolder = "";
        status = "";
        return true;
    }
    property string status: ""
    property bool pickerPending: false
    signal chooseFolder(string initialFolder)
    signal cancelPicker()
    readonly property string folderTitle: mountedFolder.split("/").filter(part => part !== "").pop() || ""

    function seatFolder(path) {
        if (!visible || !mechanism.lidOpen || physicalCassette)
            return false;
        const cleaned = Policy.cleanFolder(path);
        if (!cleaned)
            return false;
        mountedFolder = cleaned;
        mechanism.lidOpen = false;
        status = "";
        return true;
    }

    function eject() {
        if (!mechanism.lidOpen || !seated || pickerPending)
            return false;
        if (physicalCassette) {
            ejectPhysicalCassette(physicalCassette);
            return true;
        }
        mountedFolder = "";
        status = "";
        return true;
    }

    function choose() {
        if (!visible || !mechanism.lidOpen || pickerPending || physicalCassette)
            return;
        status = "";
        chooseFolder(mountedFolder);
    }

    onVisibleChanged: if (!visible && pickerPending) cancelPicker()

    MediaCassetteBay {
        id: mechanism
        objectName: "mediaDeckTapeBMechanism"
        anchors.fill: parent
        rearEdgeY: tape.rearEdgeY
        insetFromLeft: tape.insetFromLeft
        flatPane: tape.flatPaneWidth > 0
        lidName: "Tape B"
        flatPaneWidth: tape.flatPaneWidth
        physicalCassette: tape.physicalCassette
        media: tape.seated ? { identity: tape.folder, title: tape.folderTitle,
            artist: "TAPE B", album: "", playing: false, positionSeconds: -1, durationSeconds: -1 } : null
        plastic: tape.material.base
        edge: tape.material.edge
        highlight: tape.material.highlight
        recess: tape.material.recess
        ink: tape.ink
    }

    Text {
        text: "TAPE B"
        visible: tape.flatPaneWidth <= 0 || mechanism.lidOpen
        y: 14
        color: tape.ink
        font.pixelSize: 10
        anchors.horizontalCenter: parent.horizontalCenter
    }

    Row {
        visible: tape.flatPaneWidth <= 0 || mechanism.lidOpen
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 14
        spacing: 7
        Repeater {
            model: mechanism.lidOpen ? (tape.seated ? (tape.physicalCassette ? ["EJECT", "CLOSE"] : ["FOLDER", "EJECT", "CLOSE"])
                : ["FOLDER", "CLOSE"])
                : [tape.seated ? tape.folderTitle : "OPEN"]
            delegate: Text {
                required property string modelData
                text: modelData
                objectName: "mediaDeckTapeBAction-" + (!mechanism.lidOpen ? "OPEN" : modelData)
                width: mechanism.lidOpen ? implicitWidth : Math.min(implicitWidth, tape.width)
                height: 15
                font.pixelSize: 10
                color: link.containsMouse || activeFocus ? "#FF9C57" : tape.ink
                activeFocusOnTab: visible
                Keys.onReturnPressed: event => { if (!event.isAutoRepeat) activate(); }
                Keys.onSpacePressed: event => { if (!event.isAutoRepeat) activate(); }
                elide: Text.ElideRight
                Accessible.role: Accessible.Button
                Accessible.name: !mechanism.lidOpen ? "Open Tape B" : modelData
                function activate() {
                    if (!mechanism.lidOpen) mechanism.toggleLid();
                    else if (modelData === "FOLDER") tape.choose();
                    else if (modelData === "EJECT") tape.eject();
                    else mechanism.toggleLid();
                }
                Accessible.onPressAction: activate()
                MouseArea { id: link; anchors.fill: parent; hoverEnabled: true; onClicked: parent.activate() }
            }
        }
    }
    Text {
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        width: tape.width
        horizontalAlignment: Text.AlignHCenter
        font.pixelSize: 9
        color: "#FF9C57"
        elide: Text.ElideRight
        anchors.bottomMargin: 30
        text: tape.status
    }
}
