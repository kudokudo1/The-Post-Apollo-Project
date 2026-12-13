import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"
import "../widgets/FinanceChassisPolicy.js" as ChassisPolicy
import "../widgets/WidgetPositionPolicy.js" as PositionPolicy
import "../services/speech" as Speech

// Cherry is a new utility next to Power, not a replacement for Forest's tree.
Scope {
    id: root
    property alias screen: dockWindow.screen
    property bool menuOpen: false
    // No default recorder. Only an admitted host may provide this broker.
    property var microphoneHost: null
    property string reviewedTranscript: ""
    onMenuOpenChanged: if (!menuOpen && voiceInput.busy) voiceInput.cancel()
    // One speech service and one fixed dock; independent reader surface.
    property string chassisLevel: "compact"
    property bool dimensionLocked: false
    property var geometryStore: null
    property bool geometryRecovered: false
    property bool keepOpen: false
    property bool startupReopen: false
    property bool startupVisibilityTouched: false
    readonly property bool geometryReady: !geometryStore || geometryRecovered
    readonly property string geometryStorageState: geometryStore ? geometryStore.storageState : "unavailable"
    readonly property var savedGeometry: geometryStore && screen
        ? geometryStore.recordForOutput("cherry", screen.name) : null
    readonly property bool geometryDeferred: !!savedGeometry && savedGeometry.positionDeferred
    readonly property string storedLevel: chassisLevel === "fullscreen" ? "large" : chassisLevel
    readonly property bool geometryMatchesSaved: !!savedGeometry && !geometryDeferred
        && savedGeometry.level === storedLevel
        && savedGeometry.positionLocked === positionLocked
        && savedGeometry.dimensionLocked === dimensionLocked
        && savedGeometry.keepOpen === keepOpen && savedGeometry.startupReopen === startupReopen
        && samePosition(savedGeometry.position, requestedPosition)
    readonly property bool geometrySaveAvailable: geometryReady && !!screen
        && (geometryStorageState === "ready" || geometryStorageState === "empty")
        && (!requestedPosition || requestedPosition.output === screen.name)
        && !geometryMatchesSaved
    readonly property string geometryStorageReadout: !geometryReady ? "READING SAVED GEOMETRY"
        : geometryStorageState === "saving" ? "SAVING"
        : geometryStorageState === "error" || geometryStorageState === "unsupported"
            ? "STORAGE " + geometryStorageState.toUpperCase() + " // " + geometryStore.errorCode
        : geometryStorageState === "unavailable" ? "STORAGE UNAVAILABLE"
        : geometryDeferred ? "OTHER OUTPUT SAVED // EXPLICIT REPLACEMENT REQUIRED"
        : geometryMatchesSaved ? "SAVED" : "SESSION ONLY // NOT SAVED"
    function samePosition(a,b) {
        if (!a || !b) return !a && !b;
        return a.output === b.output && a.x === b.x && a.y === b.y;
    }
    function recoverGeometry() {
        if (geometryRecovered || !geometryStore) return false;
        if (geometryStorageState === "loading" || geometryStorageState === "saving") return false;
        if (geometryStorageState === "ready" && !screen) return false;
        if (geometryStorageState === "ready" && savedGeometry) {
            chassisLevel = savedGeometry.level === "large" ? "fullscreen" : savedGeometry.level;
            requestedPosition = savedGeometry.position;
            positionLocked = savedGeometry.positionLocked;
            dimensionLocked = savedGeometry.dimensionLocked;
            keepOpen = savedGeometry.keepOpen === true;
            startupReopen = savedGeometry.startupReopen === true;
            if (startupReopen && !geometryDeferred && !startupVisibilityTouched) menuOpen = true;
        }
        geometryRecovered = true;
        return true;
    }
    function saveGeometry(replaceOtherOutput) {
        if (!menuOpen || !geometryStore || !geometrySaveAvailable
                || typeof replaceOtherOutput !== "boolean" || replaceOtherOutput !== geometryDeferred) return false;
        return geometryStore.save("cherry", {level:storedLevel, position:requestedPosition,
            positionLocked:positionLocked, dimensionLocked:dimensionLocked,
            keepOpen:keepOpen, startupReopen:startupReopen});
    }
    function setLifecyclePreferences(keep,reopen) {
        if (!menuOpen || !geometryReady || typeof keep !== "boolean" || typeof reopen !== "boolean") return false;
        keepOpen = keep;
        startupReopen = reopen;
        return true;
    }
    function toggle() {
        startupVisibilityTouched = true;
        if (menuOpen && keepOpen) return false;
        menuOpen = !menuOpen;
        return true;
    }
    function requestClose(explicitClose) {
        startupVisibilityTouched = true;
        if (keepOpen && explicitClose !== true) return false;
        menuOpen = false;
        return true;
    }
    onGeometryStoreChanged: Qt.callLater(root.recoverGeometry)
    onScreenChanged: Qt.callLater(root.recoverGeometry)
    Connections {
        target: root.geometryStore
        function onStorageStateChanged() { Qt.callLater(root.recoverGeometry); }
    }

    property bool positionLocked: false
    property var requestedPosition: null
    readonly property var positionOutput: screen ? ({x: 0, y: 0, width: viewportWidth, height: viewportHeight}) : null
    // Reserve the bottom dock strip; the full reader footprint includes glow gutters.
    readonly property var positionArea: screen ? ({x: 10, y: 10, width: viewportWidth - 20, height: viewportHeight - 90}) : null
    readonly property var positionFootprint: ({width: readerWindow.implicitWidth, height: readerWindow.implicitHeight})
    // Old frame ended 205px from right and 90px from bottom.
    // The independent window adds 10px gutters around that same frame.
    readonly property var defaultPosition: ({x: viewportWidth - 195 - positionFootprint.width,
                                            y: viewportHeight - 80 - positionFootprint.height})
    readonly property var resolvedPosition: requestedPosition && screen && requestedPosition.output === screen.name
        ? PositionPolicy.leftBottomMargins(positionOutput, positionArea, positionFootprint, requestedPosition) : null
    readonly property var resolvedDefault: PositionPolicy.leftBottomMargins(positionOutput, positionArea, positionFootprint, defaultPosition)
    readonly property bool manualPositionActive: !!resolvedPosition && resolvedPosition.ok
    readonly property int effectiveLeft: manualPositionActive ? resolvedPosition.left : resolvedDefault.ok ? resolvedDefault.left : 10
    readonly property int effectiveBottom: manualPositionActive ? resolvedPosition.bottom : resolvedDefault.ok ? resolvedDefault.bottom : 80
    function requestPosition(output, x, y) {
        if (!menuOpen || !geometryReady || positionLocked || !screen || screen.name !== output) return false;
        const target = PositionPolicy.leftBottomMargins(positionOutput, positionArea, positionFootprint, {x:x,y:y});
        if (!target.ok) return false;
        requestedPosition = {output:output, x:Math.round(target.x), y:Math.round(target.y)};
        return true;
    }
    function requestLocks(lockPosition, lockDimensions) {
        if (!menuOpen || !geometryReady || typeof lockPosition !== "boolean" || typeof lockDimensions !== "boolean") return false;
        if (lockPosition && !positionLocked) {
            if (!screen || !requestPosition(screen.name, effectiveLeft, viewportHeight - effectiveBottom - positionFootprint.height)) return false;
        }
        positionLocked = lockPosition;
        dimensionLocked = lockDimensions;
        return true;
    }
    function requestChassisLevel(level) {
        if (!menuOpen || !geometryReady || dimensionLocked || ChassisPolicy.levels.indexOf(level) < 0) return false;
        chassisLevel = level;
        return true;
    }
    readonly property int viewportWidth: screen && screen.width > 0 ? screen.width : 635
    readonly property int viewportHeight: screen && screen.height > 0 ? screen.height : 530
    readonly property int targetWidth: chassisLevel === "compact" ? 562 : chassisLevel === "expanded" ? 1000 : viewportWidth
    readonly property int targetHeight: chassisLevel === "compact" ? 440 : chassisLevel === "expanded" ? 800 : viewportHeight

    Component.onCompleted: Qt.callLater(root.recoverGeometry)

    // Observation only: expose bounded lifecycle values, never the service
    // object, its request text, or execution methods.
    readonly property string tomographVoiceState: speech.state
    readonly property bool tomographVoiceBusy: speech.busy
    Speech.HyperVoiceService { id: speech }
    Speech.HyperVoiceInputService {
        id: voiceInput
        microphoneHost: root.microphoneHost
        onTranscriptReady: text => { root.reviewedTranscript = text; }
    }

    PanelWindow {
        id: dockWindow
        objectName: "hyperVoiceWindow"
        anchors { bottom: true; right: true }
        margins { bottom: 10; right: 73 }
        implicitWidth: 70
        implicitHeight: 70
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        mask: Region { item: cherryButton }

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
            onLeftClicked: root.toggle()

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
    }

    PanelWindow {
        id: readerWindow
        objectName: "hyperVoiceReaderWindow"
        screen: dockWindow.screen
        anchors { bottom: true; left: true }
        margins { bottom: root.effectiveBottom; left: root.effectiveLeft }
        implicitWidth: Math.max(1, Math.min(root.targetWidth, root.screen ? root.viewportWidth - 73 : 562) - 122)
        implicitHeight: Math.max(1, Math.min(root.targetHeight, root.screen ? root.viewportHeight - 90 : 440) - 70)
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.keyboardFocus: root.menuOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
        mask: Region {
            x: panel.x
            y: panel.y
            width: root.menuOpen ? panel.width : 0
            height: root.menuOpen ? panel.height : 0
        }

        WindowPanelFrame {
            id: panel
            objectName: "hyperVoicePanel"
            x: 10
            y: 10
            width: Math.max(1, readerWindow.width - 20)
            height: Math.max(1, readerWindow.height - 20)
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
            positionSupported: true
            geometryOutputName: root.screen ? root.screen.name : ""
            geometryOutput: root.positionOutput
            geometryArea: root.positionArea
            geometryFootprint: root.positionFootprint
            positionCustom: root.requestedPosition !== null
            positionReadout: root.manualPositionActive ? "CUSTOM" : "DOCK DEFAULT"
            lockSupported: true
            positionLocked: root.positionLocked
            onManagedPositionRequested: (output,x,y) => root.requestPosition(output,x,y)
            onManagedPositionResetRequested: if (root.menuOpen && root.geometryReady && !root.positionLocked) root.requestedPosition = null
            onManagedLocksRequested: (lockPosition,lockDimensions) => root.requestLocks(lockPosition,lockDimensions)
            onManagedSizeRequested: level => root.requestChassisLevel(level)
            geometryReady: root.geometryReady
            lifecycleSupported: true
            keepOpen: root.keepOpen
            startupReopen: root.startupReopen
            persistenceSupported: !!root.geometryStore
            persistenceAvailable: root.geometrySaveAvailable
            persistenceDeferred: root.geometryDeferred
            persistenceReadout: root.geometryStorageReadout
            onManagedLifecycleRequested: (keep,reopen) => root.setLifecyclePreferences(keep,reopen)
            onManagedGeometrySaveRequested: replaceOtherOutput => root.saveGeometry(replaceOtherOutput)
            onManagedCloseRequested: root.requestClose(true)
            managedBodyItem: cherryBody
            Column {
                id: cherryBody
                parent: panel.managedBodyHost
                anchors.fill: parent
                spacing: 8

                Row {
                    width: parent.width
                    height: 26
                    spacing: 6
                    GohuText {
                        width: Math.max(0, parent.width - engineSelector.width - parent.spacing)
                        height: parent.height
                        text: "TEXT TO SPEECH // LOCAL"
                        color: Colors.cyan
                        font.pixelSize: 12
                        elide: Text.ElideRight
                    }
                    ActionButton {
                        id: engineSelector
                        width: 100
                        height: parent.height
                        label: speech.warm ? "PIPER WARM" : speech.selectedEngine === "piper" ? "PIPER" : "ESPEAK"
                        accentColor: Colors.cyan
                        acceptedButtons: Qt.LeftButton
                        available: !speech.busy && !speech.warm
                        onLeftClicked: speech.toggleEngine()
                    }
                }

                Rectangle {
                    width: parent.width
                    height: Math.max(60, parent.height - 205)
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
                                if (!panel.dismissMenus()) root.requestClose(false);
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
                        available: editor.length > 0 || !!root.reviewedTranscript
                        onLeftClicked: { editor.clear(); root.reviewedTranscript = ""; }
                    }
                    ActionButton {
                        width: (parent.width - 18) / 4
                        height: parent.height
                        label: "READ"
                        accentColor: Colors.orange
                        acceptedButtons: Qt.LeftButton
                        available: !voiceInput.busy && !speech.busy && editor.text.trim().length > 0
                        onLeftClicked: speech.speak(editor.text)
                    }
                    ActionButton {
                        width: (parent.width - 18) / 4
                        height: parent.height
                        label: "STOP"
                        accentColor: Colors.red
                        acceptedButtons: Qt.LeftButton
                        available: (speech.busy || speech.warm) && speech.state !== "STOPPING"
                        onLeftClicked: speech.stop()
                    }
                }

                Row {
                    width: parent.width
                    height: 30
                    spacing: 6
                    ActionButton {
                        width: (parent.width - 18) / 4
                        height: parent.height
                        label: "LISTEN"
                        accentColor: Colors.cyan
                        acceptedButtons: Qt.LeftButton
                        available: voiceInput.available && !speech.busy && !root.reviewedTranscript
                        onLeftClicked: voiceInput.listen()
                    }
                    ActionButton {
                        width: (parent.width - 18) / 4
                        height: parent.height
                        label: "FINISH"
                        accentColor: Colors.orange
                        acceptedButtons: Qt.LeftButton
                        available: voiceInput.state === "LISTENING"
                        onLeftClicked: voiceInput.finish()
                    }
                    ActionButton {
                        width: (parent.width - 18) / 4
                        height: parent.height
                        label: "END"
                        accentColor: Colors.red
                        acceptedButtons: Qt.LeftButton
                        available: voiceInput.busy && voiceInput.state !== "STOPPING"
                        onLeftClicked: voiceInput.cancel()
                    }
                    ActionButton {
                        width: (parent.width - 18) / 4
                        height: parent.height
                        label: "INSERT"
                        accentColor: Colors.cyan
                        acceptedButtons: Qt.LeftButton
                        available: !!root.reviewedTranscript && !voiceInput.busy
                        onLeftClicked: {
                            editor.insert(editor.cursorPosition, root.reviewedTranscript);
                            root.reviewedTranscript = "";
                        }
                    }
                }
                GohuText {
                    width: parent.width
                    height: 18
                    text: root.reviewedTranscript ? "TRANSCRIPT READY // INSERT TO REVIEW" : voiceInput.statusText
                    color: Colors.cyan
                    font.pixelSize: 12
                    elide: Text.ElideRight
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
    }

    // Closing the panel only hides it; STOP owns cancellation. No implicit
    // speech is started by opening, pasting, focusing or closing the panel.
}
