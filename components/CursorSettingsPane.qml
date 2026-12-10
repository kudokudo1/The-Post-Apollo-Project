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
        available: CursorSettings.theme === "soul"
        onLeftClicked: CursorSettings.setAnimation(!CursorSettings.animationEnabled)
    }
    GohuText { width: parent.width; text: "INTENSITY // " + CursorSettings.intensity + "%"; color: Colors.orange; font.pixelSize: 11 }
    Flow {
        width: parent.width
        spacing: 4
        Repeater {
            model: [0, 25, 50, 75, 100]
            ActionButton {
                required property int modelData
                width: Math.max(0, (pane.width - 8) / 3)
                height: 30
                label: modelData + "%"
                accentColor: Colors.orange
                selected: CursorSettings.intensity === modelData
                available: CursorSettings.theme === "soul" && CursorSettings.animationEnabled
                onLeftClicked: CursorSettings.setIntensity(modelData)
            }
        }
    }
    ActionButton {
        width: parent.width
        height: 32
        label: "RESET DRAFT"
        accentColor: Colors.yellow
        onLeftClicked: CursorSettings.resetDraft()
    }
    ActionButton {
        width: parent.width
        height: 32
        label: "APPLY // RUNTIME NOT CONNECTED"
        labelPixelSize: 10
        available: false
    }
    GohuText {
        width: parent.width
        text: "Shared session draft. No compositor changes or startup writes. Live activation is a separate milestone."
        font.pixelSize: 10
        color: Colors.white
        wrapMode: Text.WordWrap
    }
}
