import QtQuick
import qs.services.input

// Both hosts share this UI and the same singleton. Navigation stays local.
Column {
    id: pane
    objectName: "sharedCursorSettingsPane"
    spacing: 8
    GohuText {
        width: parent.width
        text: "CURSOR // APPEARANCE"
        color: Colors.cyan
        font.pixelSize: 12
        wrapMode: Text.WordWrap
    }
    GohuText {
        width: parent.width
        text: CursorSettings.status
        color: Colors.yellow
        font.pixelSize: 10
        wrapMode: Text.WordWrap
    }
    GohuText { width: parent.width; text: "THEME"; color: Colors.white; font.pixelSize: 11 }
    Row {
        width: parent.width
        spacing: 4
        Repeater {
            model: CursorSettings.themes
            ActionButton {
                required property string modelData
                width: Math.max(0, (pane.width - 4) / 2)
                height: 32
                label: modelData.toUpperCase()
                accentColor: Colors.orange
                selected: CursorSettings.theme === modelData
                available: !CursorSettings.busy
                onLeftClicked: CursorSettings.selectTheme(modelData)
            }
        }
    }
    GohuText { width: parent.width; text: "SIZE // " + CursorSettings.cursorSize + " PX"; color: Colors.white; font.pixelSize: 11 }
    Flow {
        width: parent.width
        spacing: 4
        Repeater {
            model: CursorSettings.sizes
            ActionButton {
                required property int modelData
                width: Math.max(0, (pane.width - 8) / 3)
                height: 30
                label: String(modelData)
                accentColor: Colors.orange
                selected: CursorSettings.cursorSize === modelData
                available: !CursorSettings.busy
                onLeftClicked: CursorSettings.selectSize(modelData)
            }
        }
    }
    ActionButton {
        width: parent.width
        height: 34
        label: CursorSettings.animationEnabled ? "ANIMATION // ON" : "ANIMATION // OFF"
        accentColor: Colors.magenta
        selected: CursorSettings.animationEnabled
        available: !CursorSettings.busy && CursorSettings.theme === "soul"
        onLeftClicked: CursorSettings.setAnimation(!CursorSettings.animationEnabled)
    }
    GohuText {
        width: parent.width
        text: "INTENSITY // 75% // NATIVE MOTION PENDING"
        color: Colors.orange
        font.pixelSize: 11
        wrapMode: Text.WordWrap
    }
    ActionButton {
        width: parent.width
        height: 32
        label: "RESET DRAFT"
        accentColor: Colors.yellow
        available: !CursorSettings.busy
        onLeftClicked: CursorSettings.resetDraft()
    }
    GohuText {
        width: parent.width
        text: "LIVE // " + CursorSettings.liveLabel
        color: Colors.cyan
        font.pixelSize: 10
        wrapMode: Text.WordWrap
    }
    ActionButton {
        width: parent.width
        height: 32
        label: "INSPECT LIVE CURSOR"
        accentColor: Colors.yellow
        available: !CursorSettings.busy
        onLeftClicked: CursorSettings.inspect()
    }
    ActionButton {
        width: parent.width
        height: 32
        label: "REVIEW APPLY SOUL"
        accentColor: Colors.green
        available: !CursorSettings.busy && CursorSettings.canApply && CursorSettings.theme === "soul" && !CursorSettings.review
        onLeftClicked: CursorSettings.prepare("apply")
    }
    ActionButton {
        width: parent.width
        height: 32
        label: "REVIEW RESTORE ORIGINAL"
        accentColor: Colors.orange
        available: !CursorSettings.busy && CursorSettings.canRestore && !CursorSettings.review
        onLeftClicked: CursorSettings.prepare("restore")
    }
    ActionButton {
        width: parent.width
        height: visible ? 34 : 0
        visible: CursorSettings.review !== null
        label: CursorSettings.review && CursorSettings.review.action === "restore" ? "CONFIRM RESTORE" : "CONFIRM APPLY"
        accentColor: Colors.green
        available: !CursorSettings.busy
        onLeftClicked: CursorSettings.confirm()
    }
    ActionButton {
        width: parent.width
        height: visible ? 32 : 0
        visible: CursorSettings.review !== null
        label: "CANCEL"
        accentColor: Colors.red
        available: !CursorSettings.busy
        onLeftClicked: CursorSettings.cancel()
    }
    GohuText {
        width: parent.width
        text: "LIVE SESSION ONLY // restore before changing Soul size or animation. Application-provided cursors may remain unchanged. No startup writes."
        font.pixelSize: 10
        color: Colors.white
        wrapMode: Text.WordWrap
    }
}
