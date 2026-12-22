import QtQuick
import "../components"
import "../components/MediaCassettePhysical.js" as Physical

// Independent, read-only cassette seat. This has no route to Tape A's player.
Item {
    id: tape
    required property var material
    property real rearEdgeY: 10
    property bool insetFromLeft: false
    property real flatPaneWidth: 0
    property bool squarePane: false
    property bool panePresentingScreen: false
    property real squareCoverSeal: 0
    property real joinedLidExtension: 0
    property color ink: "#55CFCA"
    readonly property alias bay: mechanism
    property var physicalCassette: null
    readonly property string folder: physicalCassette?.folder ?? ""
    readonly property bool seated: !!physicalCassette
    signal ejectPhysicalCassette(var cassette)

    function seatPhysicalCassette(cassette) {
        if (!Physical.valid(cassette) || seated || !visible || !mechanism.lidOpen) return false;
        physicalCassette = cassette;
        return true;
    }
    function releasePhysicalCassette(cassette) {
        if (physicalCassette !== cassette) return false;
        physicalCassette = null;
        return true;
    }

    MediaCassetteBay {
        id: mechanism
        objectName: "mediaDeckTapeBMechanism"
        anchors.fill: parent
        rearEdgeY: tape.rearEdgeY
        insetFromLeft: tape.insetFromLeft
        flatPane: tape.flatPaneWidth > 0
        lidName: "Tape B"
        joinedLidExtension: tape.joinedLidExtension
        flatPaneWidth: tape.flatPaneWidth
        squarePane: tape.squarePane
        panePresentingScreen: tape.panePresentingScreen
        squareCoverSeal: tape.squareCoverSeal
        physicalCassette: tape.physicalCassette
        onSecondaryRequested: exact => tape.ejectPhysicalCassette(exact)
        plastic: tape.material.base
        edge: tape.material.edge
        highlight: tape.material.highlight
        recess: tape.material.recess
        ink: tape.ink
    }

}
