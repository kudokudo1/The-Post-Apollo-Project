import Quickshell
import QtQuick
import Quickshell.Io
import "../components"
import "../widgets" as Widgets
import "../widgets/WidgetTitleDragPolicy.js" as TitleDrag
import QtQuick.Effects
import Quickshell.Wayland
import Qt5Compat.GraphicalEffects

PanelWindow {
    id: powerWindow
    property Item dockHost: null
    readonly property alias dockButtonItem: powerButton
    // Keep the menu surface mounted for the lifetime of this module. Repeated
    // destruction/recreation moves Qt Quick render resources across windows
    // and can crash even without keyboard focus. The closed surface is fully
    // transparent, has an empty input region when dock-hosted, and takes no
    // keyboard focus; only its visible menu content is toggled.
    visible: true
    exclusiveZone: 0
    property bool menuOpen: false
    readonly property alias placementOwner:placement
    property bool confirmShutdown: false
    property bool confirmReboot: false
    property int clickCount: 0
    property int pressCount: 0
    property int selectedIndex: 0
    property int hoveredIndex: 0
    property bool keyboardActive: false

    // The dock button may be reparented into the shared dock while this
    // separate PanelWindow is unmapped. Never bind item focus to menuOpen:
    // Qt Quick can touch a delivery agent before the backing window exists.
    property bool keyboardRequested: false
    property bool keyboardFocusPending: false
    property bool keyboardFocusBoost: false
    property int keyboardFocusEpoch: 0
    readonly property bool powerPanelOpen: menuOpen || confirmShutdown || confirmReboot
    readonly property var mappedPowerWindow: powerMenu.Window.window
    readonly property bool mappedKeyboardReady: keyboardRequested && powerPanelOpen
        && backingWindowVisible && !!mappedPowerWindow && mappedPowerWindow.visible

    function toggleMenu(withKeyboard) {
        if (exitGate.phase !== "idle") {
            exitGate.cancel();
            menuOpen=false;
            return;
        }
        const opening = !menuOpen;
        keyboardRequested = false;
        keyboardActive = false;
        menuOpen = opening;
        confirmShutdown = false;
        confirmReboot = false;
        if (opening) {
            selectedIndex = 1;
            keyboardRequested = withKeyboard;
        }
    }

    function requestMappedFrame() {
        if (mappedKeyboardReady && keyboardFocusPending)
            mappedPowerWindow.update();
    }

    function acquireMappedKeyboard(epoch, frameWindow) {
        if (epoch !== keyboardFocusEpoch || frameWindow !== mappedPowerWindow
                || !mappedKeyboardReady || !keyboardFocusPending)
            return;
        keyboardFocusPending = false;
        // A bounded acquisition for the explicit keyboard shortcut only.
        // After that, OnDemand lets focus return to other windows.
        keyboardFocusBoost = true;
        powerMenu.forceActiveFocus();
        keyboardFocusRelease.restart();
    }

    onMappedKeyboardReadyChanged: {
        keyboardFocusEpoch++;
        if (mappedKeyboardReady) {
            keyboardFocusPending = true;
            Qt.callLater(powerWindow.requestMappedFrame);
        } else {
            keyboardFocusPending = false;
            keyboardFocusBoost = false;
            keyboardFocusRelease.stop();
        }
    }
    onPowerPanelOpenChanged: if (!powerPanelOpen) {
        keyboardRequested = false;
        keyboardActive = false;
    }
    Connections {
        target: powerWindow.mappedPowerWindow
        function onFrameSwapped() {
            if (powerWindow.mappedKeyboardReady && powerWindow.keyboardFocusPending) {
                const epoch = powerWindow.keyboardFocusEpoch;
                const frameWindow = powerWindow.mappedPowerWindow;
                Qt.callLater(() => powerWindow.acquireMappedKeyboard(epoch, frameWindow));
            }
        }
    }
    Timer {
        id: keyboardFocusRelease
        interval: 180
        repeat: false
        onTriggered: powerWindow.keyboardFocusBoost = false
    }

    Widgets.PowerExitCheckpointGate {
        id:exitGate
        startCheck:()=>{
            if(checkpointProcess.running) return false;
            checkpointProcess.running=true;
            return true;
        }
        cancelCheck:()=>{if(checkpointProcess.running)checkpointProcess.running=false;}
        onExitRequested: action=>powerWindow.performConfirmedExit(action)
    }
    Process {
        id:checkpointProcess
        command:["/usr/bin/python3","-B",Quickshell.shellPath("scripts/power/session_pre_exit.py")]
        onExited:(code,status)=>exitGate.complete(code,status===0)
    }
    function requestConfirmedExit(action) {
        if(exitGate.busy || exitGate.phase!=="idle") return false;
        menuOpen=true;confirmShutdown=false;confirmReboot=false;
        return exitGate.request(action);
    }
    function performConfirmedExit(action) {
        menuOpen=false;confirmShutdown=false;confirmReboot=false;
        if(action==="logout") logoutProcess.running=true;
        else if(action==="reboot") rebootProcess.running=true;
        else if(action==="shutdown") shutdownProcess.running=true;
    }

    Process {
        id: lockProcess
        command: ["swaylock"]
    }

    Process {
        id: logoutProcess
        command: ["swaymsg", "exit"]
    }

    Process {
        id: rebootProcess
        command: ["systemctl", "reboot"]
    }

    Process {
        id: shutdownProcess
        command: ["systemctl", "poweroff"]
    }

    IpcHandler {
        target: "power"

        function toggle() {
            powerWindow.toggleMenu(true);
        }
    }

    anchors {
        top: false
        bottom: true
        right: true
        left: false
    }

    // Power is a fixed transient menu with no Tesseract or durable save
    // control. Use the shared owner path for session-only placement; the
    // external dock button and every privileged action retain their owners.
    Widgets.ManagedTopLeftPlacement {
        id:placement
        widgetId:"power";outputScreen:powerWindow.screen;open:powerWindow.menuOpen
        movable:!!powerWindow.dockHost&&!powerWindow.confirmShutdown&&!powerWindow.confirmReboot
        retainPlacement:true
        footprint:({width:powerWindow.implicitWidth,height:powerWindow.implicitHeight})
        usableArea:powerWindow.screen?({x:0,y:0,width:powerWindow.screen.width,height:powerWindow.screen.height}):null
        defaultOrigin:Qt.point((powerWindow.screen?.width??220)-powerWindow.implicitWidth-10,(powerWindow.screen?.height??290)-powerWindow.implicitHeight-10)
    }
    margins {
        top: 00
        bottom: placement.custom?Math.max(0,(screen?.height??290)-implicitHeight-placement.top):10
        right: placement.custom?Math.max(0,(screen?.width??220)-implicitWidth-placement.left):10
        left: 00
    }

    implicitWidth: 220
    implicitHeight: 290

    color: "transparent"
    WlrLayershell.keyboardFocus: mappedKeyboardReady
        ? (keyboardFocusBoost ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand)
        : WlrKeyboardFocus.None

    mask: Region {
        Region {
            item: powerWindow.dockHost ? null : powerButton
        }

        Region {
            x: powerMenu.x
            y: powerMenu.y
            width: powerMenu.visible ? powerMenu.width : 0
            height: powerMenu.visible ? powerMenu.height : 0
        }
    }

    // Keep the externally hosted artwork out of the PanelWindow default
    // data list: backing-window recreation must not adopt it into a second
    // QQuickWindow while the shared dock still owns its scene graph.
    property Item hostedDockArea: Item {
        id: powerArea
        parent: powerWindow.dockHost ?? powerWindow.contentItem
        anchors.rightMargin: powerWindow.dockHost ? 10 : 0

        width: 220
        height: 290

        anchors.right: parent.right
        anchors.bottom: parent.bottom

        DockButton {
            id: powerButton
            borderEnabled: true
            normalBorderColor: Colors.white

            radius: width / 100
            width: 50
            height: 50
            z: 1

            x: 155
            y: 230

            acceptedButtons: Qt.LeftButton
            open: menuOpen || confirmShutdown || confirmReboot

            normalForegroundColor: Colors.white
            hoverForegroundColor: Colors.orange
            pressedForegroundColor: Colors.orange

            normalContentGlowColor: Colors.cyan
            hoverContentGlowColor: Colors.orange
            pressedContentGlowColor: Colors.orange

            normalDockGlowColor: Colors.cyan
            hoverDockGlowColor: Colors.orange
            pressedDockGlowColor: Colors.orange

            contentGlowIdleOpacity: 0.30
            contentGlowHoverOpacity: 0.50
            contentGlowPressedOpacity: 0.70
            contentGlowIdleRadius: 19
            contentGlowHoverRadius: 19
            contentGlowPressedRadius: 19
            contentGlowIdleSamples: 17
            contentGlowHoverSamples: 17
            contentGlowPressedSamples: 17

            softGlowSpread: 1
            softGlowIdleOpacity: 0.50
            softGlowHoverOpacity: 0.70
            softGlowPressedOpacity: 0.90

            // The original closed Power button had no wide front wash.
            // Keep that base behavior; OPEN uses the shared Git-derived 0.22.
            wideGlowIdleOpacity: 0.0
            wideGlowHoverOpacity: 0.0
            wideGlowPressedOpacity: 0.0

            contentGlowSource: powerGlyph

            GohuGlyphText {
                id: powerGlyph

                anchors.centerIn: parent
                text: "⏻"
                font.pixelSize: 35
                color: powerButton.foregroundColor
            }

            onHoverEntered: {
                console.log("Mouse entered button");
            }

            onHoverExited: {
                console.log("Mouse left button");
            }

            onPressedChanged: {
                if (pressed)
                    pressCount++;
            }

            onLeftClicked: {
                clickCount++;
                powerWindow.toggleMenu(false);

                console.log("Menu open:", menuOpen);
            }
        }
    }

    Rectangle {
        id: powerMenu

        width: 150
        height: 200
        z: 1
        color: Colors.black

        x: 35
        y: 20

        visible: menuOpen || confirmShutdown || confirmReboot
        // Focus is acquired only after the genuine mapped-window frame.

        Keys.onPressed: function (event) {
            // A confirmation overlay must not dispatch keyboard events to
            // the hidden Lock/Logout/Reboot/Shutdown selection underneath.
            // Escape cancels the overlay and returns to the ordinary menu;
            // Enter must NOT become an implicit destructive confirmation.
            if (exitGate.phase!=="idle") {
                if (event.key===Qt.Key_Escape) {exitGate.cancel();menuOpen=true;}
                else if (event.key===Qt.Key_Tab || event.key===Qt.Key_Backtab) return;
                event.accepted=true;
                return;
            }
            if (confirmShutdown || confirmReboot) {
                if (event.key === Qt.Key_Escape) {
                    confirmShutdown = false;
                    confirmReboot = false;
                    menuOpen = true;
                }
                event.accepted = true;
                return;
            }

            if (!menuOpen)
                return;
            if (event.key === Qt.Key_Escape) {
                menuOpen = false;
                event.accepted = true;
            } else if (event.key === Qt.Key_Up) {
                keyboardActive = true;

                selectedIndex--;

                if (selectedIndex < 1)
                    selectedIndex = 4;

                event.accepted = true;
            } else if (event.key === Qt.Key_Down) {
                keyboardActive = true;

                selectedIndex++;

                if (selectedIndex > 4)
                    selectedIndex = 1;

                event.accepted = true;
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                if (selectedIndex === 1) {
                    menuOpen = false;
                    lockProcess.running = true;
                } else if (selectedIndex === 2) {
                    powerWindow.requestConfirmedExit("logout");
                } else if (selectedIndex === 3) {
                    confirmReboot = true;
                } else if (selectedIndex === 4) {
                    confirmShutdown = true;
                }
            }
        }

        // A failed opted-in checkpoint preserves the current desktop.
        // Retrying or leaving without saving is a new explicit choice.
        Column {
            objectName:"powerKittyCheckpointPanel"
            anchors.fill:parent;anchors.margins:8
            visible:exitGate.phase!=="idle";spacing:6;z:15
            GohuText {
                width:parent.width;height:24
                text:"SESSION CHECKPOINT";color:Colors.cyan
                font.pixelSize:10;horizontalAlignment:Text.AlignHCenter
            }
            GohuText {
                width:parent.width;height:60
                text:exitGate.phase==="checking"?"Saving terminal layout and ending opted-in browser…"
                    :exitGate.failureCode===21?"Terminal checkpoint unavailable. Desktop remains open."
                    :exitGate.failureCode===22?"Browser clean end not verified. Desktop remains open; browser may have closed."
                    :"Session checkpoint unavailable. Desktop remains open."
                color:exitGate.phase==="failed"?Colors.orange:Colors.white
                font.pixelSize:10;wrapMode:Text.WordWrap;horizontalAlignment:Text.AlignHCenter
            }
            ActionButton {
                objectName:"powerKittyCheckpointCancel"
                width:parent.width;height:28;label:"CANCEL";accentColor:Colors.red
                onLeftClicked:exitGate.cancel()
            }
            GohuText {
                visible:exitGate.phase==="checking"
                width:parent.width;height:30
                text:"Cancel exit; a browser already ending may close."
                font.pixelSize:9;color:Colors.orange;wrapMode:Text.WordWrap;horizontalAlignment:Text.AlignHCenter
            }
            ActionButton {
                objectName:"powerKittyCheckpointRetry"
                width:parent.width;height:28;label:"RETRY";accentColor:Colors.blue
                visible:exitGate.phase==="failed"
                onLeftClicked:exitGate.retry()
            }
            ActionButton {
                objectName:"powerKittyCheckpointOverride"
                width:parent.width;height:32;label:"LEAVE WITHOUT SAVE";labelPixelSize:9;accentColor:Colors.red
                visible:exitGate.phase==="failed"
                onLeftClicked:exitGate.continueWithoutSave()
            }
        }

        // NORMAL POWER MENU
        Column {
            id: menuItems

            width: parent.width

            visible: !confirmShutdown && !confirmReboot && exitGate.phase==="idle"

            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: 15

            spacing: 7

            Text {
                id:powerHeading
                text: "POWER MENU"

                color: Colors.cyan
                font.pixelSize: 20

                anchors.horizontalCenter: parent.horizontalCenter
                WidgetTitleDrag {
                    objectName:"powerPositionDrag"
                    anchors.fill:parent
                    enabled:powerWindow.menuOpen&&placement.supported
                    snapshotReader:()=>TitleDrag.freeze(powerWindow.screen.name,placement.output,placement.usableArea,placement.footprint,placement.titleMargins)
                    submitter:(operation,args)=>placement.submit(operation,args)
                }
            }

            Rectangle {
                width: parent.width - 20
                height: 2

                color: Colors.cyan

                anchors.horizontalCenter: parent.horizontalCenter
            }

            Rectangle {
                id: lockButton

                width: parent.width
                height: 30

                color: lockMouse.pressed ? Colors.magenta : !keyboardActive && lockMouse.containsMouse ? Colors.yellow : selectedIndex === 1 ? Colors.yellow : Colors.black

                Text {
                    text: "Lock"
                    anchors.centerIn: parent

                    color: lockMouse.pressed ? Colors.black : !keyboardActive && lockMouse.containsMouse ? Colors.orange : selectedIndex === 1 ? Colors.orange : Colors.cyan

                    font.pixelSize: 20

                    layer.enabled: selectedIndex === 1 || (!keyboardActive && lockMouse.containsMouse)

                    layer.effect: DropShadow {
                        color: Colors.orange

                        opacity: 1.0

                        horizontalOffset: 0
                        verticalOffset: 0
                        radius: 30
                        samples: 60

                        transparentBorder: true
                    }
                }

                MouseArea {
                    id: lockMouse

                    anchors.fill: parent
                    hoverEnabled: true

                    onEntered: {
                        selectedIndex = 1;
                    }

                    onClicked: {
                        console.log("Lock clicked!");
                        menuOpen = false;
                        lockProcess.running = true;
                    }
                }

                DropShadow {
                    source: lockButton
                    anchors.fill: lockButton

                    color: lockMouse.pressed ? Colors.magenta : !keyboardActive && lockMouse.containsMouse ? Colors.orange : selectedIndex === 1 ? Colors.orange : Colors.cyan

                    opacity: lockMouse.pressed ? 0.55 : lockMouse.containsMouse ? 0.55 : selectedIndex === 1 ? 0.55 : 0

                    horizontalOffset: 0
                    verticalOffset: 0
                    radius: 12
                    samples: 25

                    z: -1
                    transparentBorder: true
                }
            }

            Rectangle {
                id: logoutButton

                width: parent.width
                height: 30

                color: logoutMouse.pressed ? Colors.magenta : !keyboardActive && logoutMouse.containsMouse ? Colors.yellow : selectedIndex === 2 ? Colors.yellow : Colors.black

                Text {
                    text: "Logout"
                    anchors.centerIn: parent

                    color: logoutMouse.pressed ? Colors.black : !keyboardActive && logoutMouse.containsMouse ? Colors.orange : selectedIndex === 2 ? Colors.orange : Colors.cyan

                    font.pixelSize: 20

                    layer.enabled: selectedIndex === 2 || (!keyboardActive && logoutMouse.containsMouse)

                    layer.effect: DropShadow {
                        color: Colors.orange

                        opacity: 1.0

                        horizontalOffset: 0
                        verticalOffset: 0
                        radius: 30
                        samples: 60

                        transparentBorder: true
                    }
                }

                MouseArea {
                    id: logoutMouse

                    anchors.fill: parent
                    hoverEnabled: true

                    onClicked: {
                        console.log("Logout clicked!");
                        powerWindow.requestConfirmedExit("logout");
                    }

                    onEntered: {
                        selectedIndex = 2;
                    }
                }

                DropShadow {
                    source: logoutButton
                    anchors.fill: logoutButton

                    color: logoutMouse.pressed ? Colors.magenta : selectedIndex === 2 ? Colors.orange : !keyboardActive && logoutMouse.containsMouse ? Colors.orange : Colors.cyan

                    opacity: logoutMouse.pressed ? 0.55 : selectedIndex === 2 ? 0.55 : logoutMouse.containsMouse ? 0.55 : 0

                    horizontalOffset: 0
                    verticalOffset: 0
                    radius: 12
                    samples: 25

                    z: -1
                    transparentBorder: true
                }
            }

            Rectangle {
                id: rebootButton

                width: parent.width
                height: 30

                color: rebootMouse.pressed ? Colors.red : selectedIndex === 3 ? Colors.yellow : !keyboardActive && rebootMouse.containsMouse ? Colors.yellow : Colors.black

                Text {
                    text: "Reboot"
                    anchors.centerIn: parent

                    color: rebootMouse.pressed ? Colors.black : selectedIndex === 3 ? Colors.orange : !keyboardActive && rebootMouse.containsMouse ? Colors.orange : Colors.cyan

                    font.pixelSize: 20

                    layer.enabled: selectedIndex === 3 || (!keyboardActive && rebootMouse.containsMouse)

                    layer.effect: DropShadow {
                        color: Colors.orange

                        opacity: 1.0

                        horizontalOffset: 0
                        verticalOffset: 0
                        radius: 30
                        samples: 60

                        transparentBorder: true
                    }
                }

                MouseArea {
                    id: rebootMouse

                    anchors.fill: parent
                    hoverEnabled: true

                    onClicked: {
                        console.log("Reboot clicked!");
                        confirmReboot = true;
                    }

                    onEntered: {
                        selectedIndex = 3;
                    }
                }

                DropShadow {
                    source: rebootButton
                    anchors.fill: rebootButton

                    color: rebootMouse.pressed ? Colors.red : selectedIndex === 3 ? Colors.orange : !keyboardActive && rebootMouse.containsMouse ? Colors.orange : Colors.cyan

                    opacity: rebootMouse.pressed ? 0.55 : selectedIndex === 3 ? 0.55 : rebootMouse.containsMouse ? 0.55 : 0

                    horizontalOffset: 0
                    verticalOffset: 0
                    radius: 12
                    samples: 25

                    z: -1
                    transparentBorder: true
                }
            }

            Rectangle {
                id: shutdownButton

                width: parent.width
                height: 30

                color: shutdownMouse.pressed ? Colors.red : selectedIndex === 4 ? Colors.yellow : shutdownMouse.containsMouse ? Colors.yellow : Colors.black

                Text {
                    text: "Shutdown"
                    anchors.centerIn: parent

                    color: shutdownMouse.pressed ? Colors.black : selectedIndex === 4 ? Colors.orange : shutdownMouse.containsMouse ? Colors.orange : Colors.cyan

                    font.pixelSize: 20

                    layer.enabled: selectedIndex === 4 || shutdownMouse.containsMouse

                    layer.effect: DropShadow {
                        color: Colors.orange

                        opacity: 1.0

                        horizontalOffset: 0
                        verticalOffset: 0
                        radius: 30
                        samples: 60

                        transparentBorder: true
                    }
                }

                MouseArea {
                    id: shutdownMouse

                    anchors.fill: parent
                    hoverEnabled: true

                    onClicked: {
                        console.log("Shutdown clicked!");
                        confirmShutdown = true;
                    }

                    onEntered: {
                        selectedIndex = 4;
                    }
                }

                DropShadow {
                    source: shutdownButton
                    anchors.fill: shutdownButton

                    color: shutdownMouse.pressed ? Colors.red : selectedIndex === 4 ? Colors.orange : !keyboardActive && shutdownMouse.containsMouse ? Colors.orange : Colors.cyan

                    opacity: shutdownMouse.pressed ? 0.55 : selectedIndex === 4 ? 0.55 : shutdownMouse.containsMouse ? 0.55 : 0

                    horizontalOffset: 0
                    verticalOffset: 0
                    radius: 12
                    samples: 25

                    z: -1
                    transparentBorder: true
                }
            }
        }

        DropShadow {
            id: powerMenuGlow

            source: powerMenu

            anchors.fill: powerMenu

            width: powerMenu.width - 0
            height: powerMenu.height - 0

            horizontalOffset: 0
            verticalOffset: 0
            radius: 15
            samples: 41
            z: -1

            color: Colors.cyan
            visible: menuOpen
            opacity: menuOpen ? 0.5 : 0
            transparentBorder: true
        }

        RectangularShadow {
            anchors.centerIn: powerMenu

            width: powerMenu.width - 0
            height: powerMenu.height - 0

            spread: 3
            z: -3

            visible: menuOpen
            opacity: menuOpen ? 0.7 : 0

            color: Colors.cyan
        }
    }

    // SHUTDOWN CONFIRMATION SCREEN
    Column {
        id: shutdownConfirm

        width: powerMenu.width
        height: powerMenu.height
        x: powerMenu.x
        y: powerMenu.y

        z: 10

        visible: confirmShutdown

        // anchors.horizontalCenter: parent.horizontalCenter
        // anchors.top: parent.top
        // anchors.topMargin: 25

        spacing: 20

        Text {
            text: "SHUTDOWN?"
            color: Colors.red
            font.pixelSize: 22

            anchors.horizontalCenter: parent.horizontalCenter
        }

        Rectangle {
            id: cancelshutdownButton

            width: parent.width
            height: 30

            color: cancelshutdownMouse.pressed ? Colors.magenta : cancelshutdownMouse.containsMouse ? Colors.yellow : Colors.black

            Text {
                text: "Cancel"

                color: cancelshutdownMouse.pressed ? Colors.black : cancelshutdownMouse.containsMouse ? Colors.orange : Colors.cyan

                font.pixelSize: 22
                anchors.centerIn: parent

                layer.enabled: cancelshutdownMouse.containsMouse

                layer.effect: DropShadow {
                    color: Colors.orange

                    opacity: 1.0

                    horizontalOffset: 0
                    verticalOffset: 0
                    radius: 30
                    samples: 60

                    transparentBorder: true
                }
            }

            MouseArea {
                id: cancelshutdownMouse

                anchors.fill: parent
                hoverEnabled: true

                onClicked: {
                    console.log("Shutdown cancelled!");
                    confirmShutdown = false;
                }
            }

            DropShadow {
                source: cancelshutdownButton
                anchors.fill: cancelshutdownButton

                color: cancelshutdownMouse.pressed ? Colors.magenta : cancelshutdownMouse.containsMouse ? Colors.orange : Colors.cyan

                opacity: cancelshutdownMouse.pressed ? 0.55 : cancelshutdownMouse.containsMouse ? 0.55 : 0

                horizontalOffset: 0
                verticalOffset: 0
                radius: 12
                samples: 25

                z: -1
                transparentBorder: true
            }
        }

        Rectangle {
            id: confirmshutdownButton

            width: parent.width
            height: 30

            color: confirmshutdownMouse.pressed ? Colors.red : confirmshutdownMouse.containsMouse ? Colors.yellow : Colors.black

            Text {
                text: "CONFIRM!"

                color: confirmshutdownMouse.pressed ? Colors.black : confirmshutdownMouse.containsMouse ? Colors.orange : Colors.cyan

                font.pixelSize: 20
                anchors.centerIn: parent

                layer.enabled: confirmshutdownMouse.containsMouse

                layer.effect: DropShadow {
                    color: Colors.orange

                    opacity: 1.0

                    horizontalOffset: 0
                    verticalOffset: 0
                    radius: 30
                    samples: 60

                    transparentBorder: true
                }
            }

            MouseArea {
                id: confirmshutdownMouse

                anchors.fill: parent
                hoverEnabled: true

                onClicked: {
                    console.log("Shutdown confirmed!");
                    powerWindow.requestConfirmedExit("shutdown");
                }
            }

            DropShadow {
                source: confirmshutdownButton
                anchors.fill: confirmshutdownButton

                color: confirmshutdownMouse.pressed ? Colors.red : confirmshutdownMouse.containsMouse ? Colors.orange : Colors.cyan

                opacity: confirmshutdownMouse.pressed ? 0.55 : confirmshutdownMouse.containsMouse ? 0.55 : 0

                horizontalOffset: 0
                verticalOffset: 0
                radius: 12
                samples: 25

                z: -1
                transparentBorder: true
            }
        }
    }

    // REBOOT CONFIRMATION SCREEN
    Column {
        id: rebootConfirm

        width: powerMenu.width
        height: powerMenu.height
        x: powerMenu.x
        y: powerMenu.y

        z: 10

        visible: confirmReboot

        //   anchors.horizontalCenter: parent.horizontalCenter
        //   anchors.top: parent.top
        //   anchors.topMargin: 25

        spacing: 20

        Text {
            text: "REBOOT?"
            color: Colors.red
            font.pixelSize: 22

            anchors.horizontalCenter: parent.horizontalCenter
        }

        Rectangle {
            id: cancelrebootButton

            width: parent.width
            height: 30

            color: cancelrebootMouse.pressed ? Colors.magenta : cancelrebootMouse.containsMouse ? Colors.yellow : Colors.black

            Text {
                text: "Cancel"

                color: cancelrebootMouse.pressed ? Colors.black : cancelrebootMouse.containsMouse ? Colors.orange : Colors.cyan

                font.pixelSize: 22

                anchors.centerIn: parent

                layer.enabled: cancelrebootMouse.containsMouse

                layer.effect: DropShadow {
                    color: Colors.orange

                    opacity: 1.0

                    horizontalOffset: 0
                    verticalOffset: 0
                    radius: 30
                    samples: 60

                    transparentBorder: true
                }
            }

            MouseArea {
                id: cancelrebootMouse

                anchors.fill: parent
                hoverEnabled: true

                onClicked: {
                    console.log("Reboot cancelled!");
                    confirmReboot = false;
                }
            }

            DropShadow {
                source: cancelrebootButton
                anchors.fill: cancelrebootButton

                color: cancelrebootMouse.pressed ? Colors.magenta : cancelrebootMouse.containsMouse ? Colors.orange : Colors.cyan

                opacity: cancelrebootMouse.pressed ? 0.55 : cancelrebootMouse.containsMouse ? 0.55 : 0

                horizontalOffset: 0
                verticalOffset: 0
                radius: 12
                samples: 25

                z: -1
                transparentBorder: true
            }
        }

        Rectangle {
            id: confirmrebootButton

            width: parent.width
            height: 30

            color: confirmrebootMouse.pressed ? Colors.red : confirmrebootMouse.containsMouse ? Colors.yellow : Colors.black

            Text {
                text: "CONFIRM!"

                color: confirmrebootMouse.pressed ? Colors.black : confirmrebootMouse.containsMouse ? Colors.orange : Colors.cyan

                font.pixelSize: 20

                anchors.centerIn: parent

                layer.enabled: confirmrebootMouse.containsMouse

                layer.effect: DropShadow {
                    color: Colors.orange

                    opacity: 1.0

                    horizontalOffset: 0
                    verticalOffset: 0
                    radius: 30
                    samples: 60

                    transparentBorder: true
                }
            }

            MouseArea {
                id: confirmrebootMouse

                anchors.fill: parent
                hoverEnabled: true

                onClicked: {
                    console.log("Reboot confirmed!");
                    powerWindow.requestConfirmedExit("reboot");
                }
            }

            DropShadow {
                source: confirmrebootButton
                anchors.fill: confirmrebootButton

                color: confirmrebootMouse.pressed ? Colors.red : confirmrebootMouse.containsMouse ? Colors.orange : Colors.cyan

                opacity: confirmrebootMouse.pressed ? 0.55 : confirmrebootMouse.containsMouse ? 0.55 : 0

                horizontalOffset: 0
                verticalOffset: 0
                radius: 12
                samples: 25

                z: -1
                transparentBorder: true
            }
        }
    }
}
