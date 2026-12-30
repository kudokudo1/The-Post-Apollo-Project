import QtQuick
import "../components"

// Shared original Forest diagnostics presentation; mounting owner controls CHECK.
Rectangle {
    id: menu
    property string documentSelectionRole:"owned"
    property string selectedModelName: ""
    property bool checkEnabled: false
    readonly property var passiveCapacityReport: capacityView.passiveCapacityReport
    signal closeRequested()
    color: "#110319"
    border.width: 1
    border.color: Colors.magenta
    clip: true

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onPressed: function(mouse) { mouse.accepted = true; }
        onWheel: function(wheel) { wheel.accepted = true; }
    }

    DocumentSelectionScope {
        id:diagnosticsSelection
        objectName:"forestDiagnosticsDocumentSelection"
        anchors.fill:parent;sessionEnabled:menu.visible
        selectedTextDraftHandoff:selectionDraftEligible
            && typeof SelectedTextDraftRouter.notesDestination==="function"
            && typeof SelectedTextDraftRouter.cherryDestination==="function"
            ? function(destination,text){return SelectedTextDraftRouter.request(destination,text);} : null
    }
    Item {
        id: diagnosticsHeader
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: 7
        height: 34
        GohuText {
            id:heading
            DocumentSelectionFragment {owner:diagnosticsSelection;source:heading;sequence:0;draftEligible:true}
            anchors.left: parent.left
            anchors.right: diagnosticsClose.left
            anchors.rightMargin: 5
            anchors.verticalCenter: parent.verticalCenter
            text: "FOREST // DIAGNOSTICS"
            font.pixelSize: 12
            color: Colors.magenta
            elide: Text.ElideRight
        }
        CrossCloseButton {
            id: diagnosticsClose
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: 28
            Accessible.name: "Close Forest diagnostics"
            onCloseRequested: menu.closeRequested()
        }
    }
    GohuText {
        // Observed time/status is local Copy only.
        id: diagnosticsStatus
        DocumentSelectionFragment {owner:diagnosticsSelection;source:diagnosticsStatus;sequence:10}
        anchors.top: diagnosticsHeader.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: 7
        anchors.rightMargin: 7
        height: 19
        font.pixelSize: 9
        elide: Text.ElideRight
        color: capacityView.snapshotStatus === "OBSERVED" ? Colors.green : Colors.orange
        text: capacityView.checking ? "P2C // CHECKING"
            : capacityView.snapshotStatus === "OBSERVED"
                ? "P2C CHECKED " + capacityView.lastObservedLocalTime + " / READ ONLY"
            : capacityView.snapshotStatus === "STALE"
                ? "P2C STALE // CHECK AGAIN (LAST " + capacityView.lastObservedLocalTime + ")"
            : capacityView.snapshotStatus === "NOT_CHECKED" ? "P2C // NOT CHECKED"
            : "P2C // UNAVAILABLE"
    }
    ForestHardwareCapacityView {
        id: capacityView
        documentSelection:diagnosticsSelection
        selectedModelName: menu.selectedModelName
        checkEnabled: menu.checkEnabled && menu.visible
        anchors.top: diagnosticsStatus.bottom
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: 7
    }
}
