import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"
import "../widgets/FinanceChassisPolicy.js" as ChassisPolicy
import "../services/speech" as Speech

// Cherry is a new utility next to Power, not a replacement for Forest's tree.
PanelWindow {
    id: root
    objectName: "hyperVoiceWindow"
    property bool menuOpen: false
    // The dock and speech service stay in their existing mapped window.
    property string chassisLevel: "compact"
    property bool dimensionLocked: false
    function requestChassisLevel(level) {
        if (!menuOpen || dimensionLocked || ChassisPolicy.levels.indexOf(level) < 0) return false;
        chassisLevel = level;
        return true;
    }
    readonly property int viewportWidth: screen && screen.width > 0 ? screen.width : 635
    readonly property int viewportHeight: screen && screen.height > 0 ? screen.height : 530
    readonly property int targetWidth: chassisLevel === "compact" ? 562 : chassisLevel === "expanded" ? 1000 : viewportWidth
    readonly property int targetHeight: chassisLevel === "compact" ? 440 : chassisLevel === "expanded" ? 800 : viewportHeight

    anchors { bottom: true; right: true }
    margins { bottom: 10; right: 73 }
    implicitWidth: Math.max(1, Math.min(targetWidth, screen ? viewportWidth - 73 : 562))
    implicitHeight: Math.max(1, Math.min(targetHeight, screen ? viewportHeight - 90 : 440))
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: menuOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    // Keep the closed window pointer-transparent outside the 50px dock.
    mask: Region {
        Region { item: cherryButton }
        Region {
            x: panel.x
            y: panel.y
            width: root.menuOpen ? panel.width : 0
            height: root.menuOpen ? panel.height : 0
        }
    }

    // Observation only: expose bounded lifecycle values, never the service
    // object, its request text, or execution methods.
    readonly property string tomographVoiceState: speech.state
    readonly property bool tomographVoiceBusy: speech.busy
    Speech.HyperVoiceService { id: speech }

    DockButton {
        id: cherryButton
        // Semantic border // Cherry // Hyper Voice: pink (magenta token; no pink token exists)
        borderEnabled: true
        normalBorderColor: Colors.white
        objectName: "postApolloCherryButton"
        width: 50
        height: 50
        anchors.right: parent.right
        anchors.rightMargin: 10
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 10
        radius: 0
        open: root.menuOpen
        acceptedButtons: Qt.LeftButton
        normalContentGlowColor: Colors.magenta
        normalDockGlowColor: Colors.magenta
        contentGlowSource: cherryArt
        Accessible.name: "Cherry // Hyper Voice"
        Accessible.description: "Open or close the local text-to-speech reader"
        onLeftClicked: root.menuOpen = !root.menuOpen

        Image {
            id: cherryArt
            anchors.centerIn: parent
            width: 44
            height: 44
            fillMode: Image.PreserveAspectFit
            source: cherryButton.open ? "../assets/forest/cherry-open-magenta.svg"
                : cherryButton.hovered || cherryButton.pressed ? "../assets/forest/cherry-hover-orange.svg"
                : "../assets/forest/cherry-outline.svg"
        }
    }

    WindowPanelFrame {
        id: panel
        objectName: "hyperVoicePanel"
        x: 10
        y: 10
        // The panel ends 205px from the right edge, clearing Power's
        // menu as well as its dock face. Artwork/glows stay independent.
        width: Math.max(1, root.width - 142)
        height: Math.max(1, root.height - 90)
        visible: root.menuOpen
        fillColor: Colors.black
        borderColor: Colors.magenta
        borderWidth: 1
        glowColor: Colors.magenta
        clipContent: true

        managed: true
        widgetName: "CHERRY"
        widgetHeading: "CHERRY // HYPER VOICE"
        soulExplanation: "Local text-to-speech reader. READ starts speech; STOP cancels it. Closing the panel does not stop speech."
        prismExplanation: "Magenta identifies Cherry. Orange READ starts the requested speech; red STOP cancels it. Close only hides the panel."
        currentSize: root.chassisLevel
        sizeOptions: ChassisPolicy.levels.map(level => ({id: level, label: level === "fullscreen" ? "FULL" : level.toUpperCase()}))
        dimensionLocked: root.dimensionLocked
        // Dock and panel share one surface; do not advertise movement or
        // position locking until an independently bounded panel is enrolled.
        onManagedSizeRequested: level => root.requestChassisLevel(level)
        onManagedCloseRequested: root.menuOpen = false
        managedBodyItem: cherryBody
        Column {
            id: cherryBody
            parent: panel.managedBodyHost
            anchors.fill: parent
            spacing: 8

            GohuText {
                width: parent.width
                height: 18
                text: "TEXT TO SPEECH // LOCAL"
                color: Colors.cyan
                font.pixelSize: 12
            }

            Rectangle {
                width: parent.width
                height: Math.max(60, parent.height - 161)
                color: Colors.dark
                border.width: 1
                border.color: editor.activeFocus ? Colors.orange : Colors.cyan
                clip: true

                Flickable {
                    id: scroll
                    anchors.fill: parent
                    anchors.margins: 8
                    contentWidth: width
                    contentHeight: Math.max(height, editor.implicitHeight + 4)
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    TextEdit {
                        id: editor
                        width: scroll.width
                        height: Math.max(scroll.height, implicitHeight)
                        wrapMode: TextEdit.Wrap
                        textFormat: TextEdit.PlainText
                        selectByMouse: true
                        color: Colors.white
                        selectionColor: Colors.magenta
                        selectedTextColor: Colors.white
                        font.family: "GohuFont 11 Nerd Font Mono"
                        font.pixelSize: 14
                        Accessible.name: "Text to read aloud"
                        Keys.onEscapePressed: {
                            if (!panel.dismissMenus()) root.menuOpen = false;
                        }
                    }

                    GohuText {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        visible: editor.length === 0
                        color: Colors.cyan
                        opacity: 0.65
                        font.pixelSize: 14
                        text: "Paste or type text..."
                    }
                }
            }

            Row {
                width: parent.width
                height: 34
                spacing: 6

                ActionButton {
                    width: (parent.width - 18) / 4
                    height: parent.height
                    label: "PASTE"
                    accentColor: Colors.cyan
                    acceptedButtons: Qt.LeftButton
                    onLeftClicked: {
                        editor.forceActiveFocus();
                        if (editor.canPaste) {
                            editor.selectAll();
                            editor.paste();
                        }
                    }
                }
                ActionButton {
                    width: (parent.width - 18) / 4
                    height: parent.height
                    label: "CLEAR"
                    accentColor: Colors.cyan
                    acceptedButtons: Qt.LeftButton
                    available: editor.length > 0
                    onLeftClicked: editor.clear()
                }
                ActionButton {
                    width: (parent.width - 18) / 4
                    height: parent.height
                    label: "READ"
                    accentColor: Colors.orange
                    acceptedButtons: Qt.LeftButton
                    available: !speech.busy && editor.text.trim().length > 0
                    onLeftClicked: speech.speak(editor.text)
                }
                ActionButton {
                    width: (parent.width - 18) / 4
                    height: parent.height
                    label: "STOP"
                    accentColor: Colors.red
                    acceptedButtons: Qt.LeftButton
                    available: speech.busy && speech.state !== "STOPPING"
                    onLeftClicked: speech.stop()
                }
            }

            GohuText {
                width: parent.width
                height: 18
                text: speech.statusText
                color: speech.state === "FAILED" ? Colors.red
                    : speech.busy ? Colors.orange : Colors.cyan
                font.pixelSize: 12
                elide: Text.ElideRight
            }
        }
    }

    // Closing the panel only hides it; STOP owns cancellation. No implicit
    // speech is started by opening, pasting, focusing or closing the panel.
}
