import QtQuick
import qs.services.input

// Shared cursor controls. Opening either host only observes the manager.
Column {
    id: pane
    objectName: "sharedCursorSettingsPane"
    spacing: 8
    Component.onCompleted: if (visible) CursorSettings.inspect()
    onVisibleChanged: if (visible) CursorSettings.inspect()
    GohuText {
        width: parent.width
        text: "CURSOR // APPEARANCE"
        color: Colors.cyan
        font.pixelSize: 12
        wrapMode: Text.WordWrap
    }
    GohuText {
        width: parent.width
        text: "LIVE // " + CursorSettings.liveLabel
        color: Colors.cyan
        font.pixelSize: 10
        wrapMode: Text.WordWrap
    }
    GohuText {
        width: parent.width
        text: CursorSettings.status
        color: Colors.white
        font.pixelSize: 10
        wrapMode: Text.WordWrap
    }
    GohuText {
        width: parent.width
        text: "SOUL SIZE // " + CursorSettings.cursorSize + " PX"
        color: Colors.magenta
        font.pixelSize: 11
    }
    Item {
        width: parent.width
        height: 40
        SelectorSlider {
            id: sizeSlider
            objectName: "soulCursorSizeSlider"
            anchors.centerIn: parent
            width: parent.height
            height: parent.width
            rotation: 90
            selectorProfile: "step"
            horizontalStepPresentation: true
            responsiveHardware: true
            minimumValue: 0
            maximumValue: CursorSettings.sizes.length - 1
            valueStep: 1
            valueDecimals: 0
            currentValue: CursorSettings.sizes.indexOf(CursorSettings.cursorSize)
            enabledSlider: !CursorSettings.busy
            onValueRequested: function(value) {
                CursorSettings.selectSize(CursorSettings.sizes[Math.round(value)]);
            }
        }
    }
    Row {
        width: parent.width
        Repeater {
            model: CursorSettings.sizes
            GohuText {
                required property int modelData
                width: pane.width / CursorSettings.sizes.length
                horizontalAlignment: Text.AlignHCenter
                text: String(modelData)
                color: Colors.white
                font.pixelSize: 9
            }
        }
    }
    ActionButton {
        width: parent.width
        height: 34
        label: CursorSettings.animationEnabled ? "ANIMATION // ON" : "ANIMATION // OFF"
        accentColor: Colors.magenta
        selected: CursorSettings.animationEnabled
        available: !CursorSettings.busy
        onLeftClicked: CursorSettings.setAnimation(!CursorSettings.animationEnabled)
    }
    ActionButton {
        width: parent.width
        height: 34
        label: "APPLY + REMEMBER SOUL"
        accentColor: Colors.green
        available: !CursorSettings.busy && CursorSettings.canApply
        onLeftClicked: CursorSettings.applySelection()
    }
    ActionButton {
        width: parent.width
        height: 34
        label: CursorSettings.persistent ? "REMEMBER ON LOGIN // ON" : "REMEMBER CURRENT SOUL"
        selected: CursorSettings.persistent
        accentColor: Colors.cyan
        available: !CursorSettings.busy && CursorSettings.runtimeAvailable
            && (CursorSettings.persistent || CursorSettings.canRemember)
        onLeftClicked: CursorSettings.togglePersistence()
    }
    ActionButton {
        width: parent.width
        height: 34
        label: "RESTORE ORIGINAL"
        accentColor: Colors.red
        available: !CursorSettings.busy && CursorSettings.canRestore
        onLeftClicked: CursorSettings.restoreOriginal()
    }
    ActionButton {
        width: parent.width
        height: visible ? 30 : 0
        visible: !CursorSettings.busy && !CursorSettings.runtimeAvailable
        label: "RETRY READBACK"
        accentColor: Colors.yellow
        available: !CursorSettings.busy
        onLeftClicked: CursorSettings.inspect()
    }
    GohuText {
        width: parent.width
        text: (CursorSettings.persistent ? (CursorSettings.savedMatchesLive ? "LOGIN PREFERENCE SAVED" : "LOGIN PREFERENCE SAVED // LIVE DIFFERS") : "NO LOGIN PREFERENCE SAVED") + " // Application-owned cursors may remain unchanged."
        font.pixelSize: 10
        color: Colors.white
        wrapMode: Text.WordWrap
    }
}
