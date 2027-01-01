import QtQuick
import "../../components"
import "PhoneReadPermissionView.js" as ReadPermission
import "../../services/connections/ConnectionsBrokerPolicy.js" as BrokerPolicy

Column {
    id: devicePermissions
    property string mode: "UNKNOWN"
    property bool busy: false
    property bool stageBlocked: false
    property string statusDetail: ""
    signal toggleRequested(string capability)
    readonly property var sendRequirement: BrokerPolicy.requirement("blueferry-phone")
    readonly property var sendDecision: BrokerPolicy.decision({
        provider: "blueferry-phone", consumer: "social-phone", operation: "messages.send"
    })
    readonly property var notificationSendDecision: BrokerPolicy.decision({
        provider: "blueferry-phone", consumer: "notifications-phone", operation: "messages.send"
    })
    spacing: 5
    Text {
        width: parent.width
        text: "PERMISSIONS // PERSONAL IPHONE"
        color: Colors.cyan
        font.pixelSize: 12
        font.bold: true
        wrapMode: Text.WordWrap
    }
    Text {
        width: parent.width
        text: devicePermissions.busy ? "CHECKING OR SAVING..."
              : devicePermissions.mode === "UNKNOWN"
                ? "READ PERMISSIONS NOT VERIFIED // " + devicePermissions.statusDetail
                : "Saved local Personal read preference for the selected phone."
        color: Colors.white
        font.pixelSize: 10
        wrapMode: Text.WordWrap
    }
    Repeater {
        model: ["MESSAGES", "CONTACTS"]
        delegate: ActionButton {
            required property string modelData
            objectName: "phoneReadPermission" + modelData
            width: devicePermissions.width
            height: 32
            readonly property bool granted: ReadPermission.allowed(
                devicePermissions.mode, modelData)
            label: modelData + " READ // "
                + (devicePermissions.mode === "UNKNOWN" ? "NOT VERIFIED"
                   : granted ? "ON — TURN OFF" : "OFF — TURN ON")
            labelPixelSize: 9
            accentColor: granted ? Colors.green : Colors.cyan
            interactive: !devicePermissions.busy
                         && !devicePermissions.stageBlocked
                         && devicePermissions.mode !== "UNKNOWN"
            onTriggered: devicePermissions.toggleRequested(modelData)
        }
    }
    Text {
        width: parent.width
        text: "SEND // NOT CONNECTED YET"
              + (devicePermissions.sendRequirement.known
                 && devicePermissions.sendDecision.reason === "TRUSTED_BROKER_NOT_ACTIVATED"
                 ? " — UNIVERSAL CONNECTIONS GRANT CLOSED" : "")
              + "\nReview requirements: APOLLO CONSOLE > SETTINGS > CONNECTIONS > PHONE // BLUEFERRY."
        color: Colors.orange
        font.pixelSize: 10
        wrapMode: Text.WordWrap
    }
    Text {
        width: parent.width
        objectName: "phoneNotificationSendReadiness"
        text: "NOTIFICATION REPLY // " + (devicePermissions.notificationSendDecision.allowed
                ? "OWNER REQUIRED" : "LOCKED")
                + "\nThe live notification's OPEN CONVERSATION action opens the available phone view. Use the separate BlueFerry client for sending until Connections grants are active."
                + "\nInline reply needs the enrolled Personal iPhone, independent signed host custody, an exact provider conversation receipt and separate send approval. Pairing or read access alone cannot enable this. iPhone chooses its SIM or messaging account."
        color: Colors.white
        font.pixelSize: 10
        wrapMode: Text.WordWrap
    }
}

