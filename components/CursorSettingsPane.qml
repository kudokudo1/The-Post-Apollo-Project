import QtQuick
import QtQuick.Controls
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
    Slider {
        id: sizeSlider
        objectName: "soulCursorSizeSlider"
        width: parent.width
        height: 28
        from: 0
        to: CursorSettings.sizes.length - 1
        stepSize: 1
        snapMode: Slider.SnapAlways
        value: CursorSettings.sizes.indexOf(CursorSettings.cursorSize)
        enabled: !CursorSettings.busy
        onMoved: CursorSettings.selectSize(CursorSettings.sizes[Math.round(value)])
        background: Rectangle {
            x: sizeSlider.leftPadding
            y: sizeSlider.topPadding + (sizeSlider.availableHeight - height) / 2
            width: sizeSlider.availableWidth
            height: 4
            color: Colors.cyan
            opacity: 0.7
        }
        handle: Rectangle {
            x: sizeSlider.leftPadding + sizeSlider.visualPosition * (sizeSlider.availableWidth - width)
            y: sizeSlider.topPadding + (sizeSlider.availableHeight - height) / 2
            width: 12
            height: 20
            radius: 2
            color: Colors.magenta
            border.color: Colors.white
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
        label: "APPLY SOUL"
        accentColor: Colors.green
        available: !CursorSettings.busy && CursorSettings.canApply
        onLeftClicked: CursorSettings.applySelection()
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
        text: "LIVE SESSION ONLY // Application-owned cursors may remain unchanged."
        font.pixelSize: 10
        color: Colors.white
        wrapMode: Text.WordWrap
    }
}
