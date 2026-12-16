import QtQuick
import "../../components"
import "../../services/system"

Column {
    id: root
    objectName: "systemHardwareNameplate"
    required property string subjectKey
    required property var identity
    property bool exposed: false
    property bool revealing: false
    readonly property string fingerprint: identity ? String(identity.fingerprint || "") : ""
    width: parent ? parent.width : 0
    spacing: 4

    onSubjectKeyChanged: revealing = false
    onFingerprintChanged: revealing = false
    onExposedChanged: if (!exposed) revealing = false

    GohuText {
        width: parent.width
        text: "HARDWARE // IDENTITY"
        color: Colors.cyan
        font.pixelSize: 12
    }
    Repeater {
        model: root.identity ? [
            ["DEVICE", root.identity.handle], ["MAKER", root.identity.maker],
            ["MODEL", root.identity.model], ["CHIPSET", root.identity.chipset],
            ["BOARD MAKER", root.identity.boardMaker], ["BOARD PRODUCT", root.identity.board],
            ["DRIVER", root.identity.driver], ["FIRMWARE", root.identity.firmware],
            ["SOURCE", root.identity.source]
        ] : [["HARDWARE", "Not reported"]]
        delegate: GohuText {
            required property var modelData
            width: root.width
            wrapMode: Text.WrapAnywhere
            textFormat: Text.PlainText
            text: modelData[0] + " // " + (modelData[1] || "Not reported")
            color: modelData[1] ? Colors.white : Colors.yellow
            font.pixelSize: 10
        }
    }
    Row {
        width: parent.width
        spacing: 4
        visible: !!root.identity
        GohuText {
            id: serialLabel
            objectName: "systemHardwareSerialLabel"
            width: Math.max(0, parent.width - (revealButton.visible ? revealButton.width + parent.spacing : 0))
            wrapMode: Text.WrapAnywhere
            textFormat: Text.PlainText
            text: "SERIAL // " + (!root.identity || !root.identity.serialCapable ? "Not reported"
                : serialLoader.item && serialLoader.item.requestKey === root.subjectKey
                    && serialLoader.item.requestFingerprint === root.fingerprint
                    ? serialLoader.item.result : "••••••••")
            font.pixelSize: 10
            color: Colors.white
        }
        ActionButton {
            id: revealButton
            objectName: "systemHardwareSerialReveal"
            width: 68
            height: 26
            visible: !!root.identity && root.identity.serialCapable
            label: root.revealing ? "HIDE" : "REVEAL"
            onTriggered: root.revealing = !root.revealing
        }
    }
    Loader {
        id: serialLoader
        active: root.exposed && root.revealing && !!root.identity && root.identity.serialCapable
        sourceComponent: SystemHardwareSerial {
            subjectKey: root.subjectKey
            fingerprint: root.fingerprint
        }
    }
}