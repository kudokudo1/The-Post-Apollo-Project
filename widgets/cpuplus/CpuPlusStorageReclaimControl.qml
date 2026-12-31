import QtQuick
import qs.services.storage
import "../../components"

Column {
    id: control
    required property var volume
    readonly property string volumeKey: StorageReclaim.key(volume)
    readonly property bool armed: volumeKey.length>0 && StorageReclaim.armedKey===volumeKey
    readonly property bool target: volumeKey.length>0 && StorageReclaim.targetKey===volumeKey
    spacing: 3
    Row {
        width: parent.width
        spacing: 6
        ActionButton {
            objectName: "filesystemReclaimButton"
            width: control.armed ? parent.width-76 : parent.width
            height: 26
            label: control.target && StorageReclaim.busy ? (StorageReclaim.waiting ? "AUTHORIZATION..." : "AUTH / RECLAIM...")
                : control.armed ? "AUTHORIZE EMPTY DATA RECLAIM" : "RECLAIM SPACE"
            labelPixelSize: 10
            available: StorageReclaim.ready && control.volumeKey.length>0 && !StorageReclaim.busy
            selected: control.armed
            onTriggered: StorageReclaim.press(control.volume)
        }
        ActionButton {
            objectName: "filesystemReclaimCancel"
            visible: control.armed
            width: 70; height: 26
            label: "CANCEL"
            accentColor: Colors.red
            redDismissPress: true
            onTriggered: StorageReclaim.disarm()
        }
    }
    SystemSlashText {
        objectName: "filesystemReclaimState"
        width: parent.width
        plainValue: control.target && StorageReclaim.feedback ? StorageReclaim.feedback
            : !StorageReclaim.checked ? "CHECKING INSTALLED STORAGE HELPER"
            : !StorageReclaim.ready ? "TRUSTED V2 STORAGE HELPER NOT INSTALLED // RECLAIM UNAVAILABLE"
            : !control.volumeKey ? "VOLUME IDENTITY UNAVAILABLE"
            : control.armed ? "EMPTY DATA ONLY // CAN CONSUME ALLOCATION SPACE // NOT A RECOVERY TOOL"
            : "EMPTY DATA BALANCE // SPACE GAIN NOT GUARANTEED"
        color: control.target && StorageReclaim.capacityOutcome==="decreased" ? Colors.red
            : control.target && StorageReclaim.capacityOutcome==="gained" ? Colors.green
            : control.target && StorageReclaim.capacityOutcome==="refused" ? Colors.orange
            : !StorageReclaim.ready ? Colors.orange : Colors.white
        font.pixelSize: 9
        wrapMode: Text.Wrap
    }
}
