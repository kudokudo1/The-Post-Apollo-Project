import QtQuick
import "../../components"

// KILL uses the shared universal lock glyph and existing process owner. The consumer supplies the existing owner's safety methods;
// this adapter never grants permissions or sends a process signal itself.
Item {
    id: root
    required property var controller
    property var taskItem: null
    property string actionKind: ""
    property color accentColor: Colors.red
    readonly property bool master: actionKind.length === 0
    readonly property bool isProtected: !!taskItem && controller.isProtected(taskItem)
    readonly property string mode: isProtected
        ? controller.lockMode(taskItem, actionKind) : ""
    readonly property bool masterUnlocked: isProtected && !master
        && controller.lockMode(taskItem, "") !== ""
    readonly property string localMode: !master && controller.localLockMode
        ? controller.localLockMode(taskItem, actionKind) : ""
    readonly property bool stickyUnlocked: mode === "sticky"
    readonly property bool unlocked: mode === "once" || stickyUnlocked
    visible: isProtected
    Accessible.name: master ? "Master process lock" : actionKind + " process lock"
    readonly property string lockDescription: masterUnlocked ? "Master authorization is active; individual lock changes do not revoke it." : "Left click: one-shot; right click: sticky."
    Accessible.description: lockDescription

    LockButton {
        id: universal
        objectName: "cpuPlusUniversalSafetyLock-" + (root.master ? "master" : root.actionKind)
        anchors.fill: parent
        locked: !root.unlocked
        lockAccent: root.accentColor
        lockedAccent: root.accentColor
        lockedInk: root.accentColor
        lockGlyphPixelSize: Math.min(15, Math.max(10, height-7))
        available: root.isProtected && root.controller.canChangeLock(root.taskItem)
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        Accessible.name: root.master ? "Master process lock" : root.actionKind + " process lock"
        Accessible.description: root.lockDescription
        idleFillColor: Colors.black
        selectedFillColor: Colors.black
        idleForegroundColor: root.accentColor
        hoverForegroundColor: root.accentColor
        selectedForegroundColor: root.accentColor
        idleBorderColor: root.accentColor
        hoverBorderColor: root.accentColor
        selectedBorderColor: root.accentColor
        idleContentGlowColor: root.accentColor
        hoverContentGlowColor: root.accentColor
        selectedContentGlowColor: root.accentColor
        normalFace: true
        onLockRequested: requestedLocked => root.controller.toggleLock(root.taskItem, root.actionKind, false)
        onRightClicked: root.controller.toggleLock(root.taskItem, root.actionKind, true)
        // The shared glyph denotes locked/unlocked. Preserve the separate
        // one-shot versus sticky grant and local-under-master distinction.
        GohuText {
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 1
            text: root.masterUnlocked && root.localMode!=="" ? (root.localMode==="sticky" ? "S+" : "+") : root.stickyUnlocked ? "S" : root.unlocked ? "1" : ""
            font.pixelSize: 7
            color: root.accentColor
            visible: text.length>0
        }
    }
}
