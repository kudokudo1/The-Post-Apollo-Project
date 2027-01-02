import QtQuick
import "../components"

// Original Forest model popup shell and header. Callers own evidence,
// preference verification, body content and placement.
Rectangle {
    id: menu
    property string heading: "FOREST // MODELS"
    property string preferenceLabel: "OFF"
    property color preferenceColor: Colors.cyan
    property string preferenceAccessibleName: "Model preferences"
    property bool preferenceEnabled: false
    property string scanLabel: "SCAN OFF"
    property bool scanEnabled: false
    property string scanPhase: "idle"
    property real scanProgress: -1
    property bool closeEnabled: true
    property alias headerItem: popupHeader
    signal preferencePressed()
    signal preferenceCanceled()
    signal preferenceRequested()
    signal scanRequested()
    signal closeRequested()
    color: Colors.black
    border.width: 1
    border.color: Colors.magenta
    clip: false
    Item {
        id: popupHeader
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: 33

        GohuText {
            anchors.left: parent.left
            anchors.leftMargin: 9
            anchors.right: preferenceSaveButton.left
            anchors.rightMargin: 4
            anchors.verticalCenter: parent.verticalCenter
            text: menu.heading
            color: Colors.magenta
            font.pixelSize: 12
            elide: Text.ElideRight
        }

        Rectangle {
            id: preferenceSaveButton
            anchors.right: scanAllButton.left
            anchors.rightMargin: 4
            anchors.verticalCenter: parent.verticalCenter
            width: 49
            height: 23
            color: Colors.dark
            border.width: 1
            border.color: menu.preferenceColor
            Accessible.name: menu.preferenceAccessibleName
            GohuText {
                anchors.centerIn: parent
                text: menu.preferenceLabel
                font.pixelSize: 8
                color: preferenceSaveButton.border.color
            }
            MouseArea {
                anchors.fill: parent
                enabled: menu.preferenceEnabled
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onPressed: menu.preferencePressed()
                onCanceled: menu.preferenceCanceled()
                onClicked: menu.preferenceRequested()
            }
        }
        LoadingActionButton {
            id: scanAllButton
            objectName: "forestModelScanAll"
            anchors.right: closeModelPopupButton.left
            anchors.rightMargin: 5
            anchors.verticalCenter: parent.verticalCenter
            width: 78
            height: 23
            label: menu.scanLabel
            labelPixelSize: 9
            idleFillColor: Colors.dark
            accentColor: Colors.cyan
            loadingPhase: menu.scanPhase
            loadingProgress: menu.scanProgress
            available: menu.scanEnabled
            unavailableOpacity: menu.scanPhase === "running" ? 1 : .78
            Accessible.name: "Scan local Ollama models, read-only"
            acceptedButtons: Qt.LeftButton
            onLeftClicked: menu.scanRequested()
        }
        // Reuse the ordinary red CloseButton contract:
        // U+00D7, red border/foreground/glow, yellow hover,
        // 17:16 ratio, and guarded ActionButton illumination.
        CrossCloseButton {
            id: closeModelPopupButton
            anchors.right: parent.right
            anchors.rightMargin: 6
            anchors.verticalCenter: parent.verticalCenter
            width: 24
            available: menu.closeEnabled
            Accessible.name: "Close Forest model selector"
            onCloseRequested: { if (menu.closeEnabled) menu.closeRequested(); }
        }
    }
}
