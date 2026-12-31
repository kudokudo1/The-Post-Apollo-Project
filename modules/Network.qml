import QtQuick
import Quickshell
import Quickshell.Io
import "../components"
import QtQuick.Layouts
import QtQuick.Effects
import Qt5Compat.GraphicalEffects
import Quickshell.Networking
import qs.services.notifications
import "NetworkReadPolicy.js" as NetworkReadPolicy

DockButton {
    id: networkDock
    property var networkWindow:null
    readonly property bool menuOpen:networkWindow?.menuOpen===true
    open:menuOpen
    readonly property var wifiObservedDevice:root.wifiDevice
    readonly property var wifiObservedNetworks:root.wifiDevice?.networks?.values??[]
    readonly property var wifiObservedActive:root.active
    readonly property bool wifiObservedEnabled:root.wifiEnabled
    readonly property var wiredObservedDevices:(Networking.devices?.values??[]).filter(device=>device&&device.type===DeviceType.Ethernet)
    readonly property bool ethernetSampleKnown:root.ethernetSampleKnown
    readonly property string ethernetObservedName:root.ethernetName
    readonly property bool ethernetObservedConnected:root.ethernetConnected
    readonly property real ethernetObservedMbps:Number(root.ethernetSpeed)||-1
    property bool connectionEditorBusy:false
    property string connectionEditorNotice:""
    property bool editorExitSeen:false
    property bool editorOutputSeen:false
    property bool editorExitOk:false
    property string editorReceipt:""
    signal connectionEditorSettled(bool ok,string notice)
    function requestConnectionManager(){
        if(!menuOpen||connectionEditorBusy||editorWorker.running)return false;
        connectionEditorBusy=true;editorExitSeen=false;editorOutputSeen=false;editorExitOk=false;editorReceipt="";
        connectionEditorNotice="OPENING CONNECTION EDITOR...";
        editorDeadline.restart();editorWorker.running=true;return true;
    }
    function finishConnectionEditor(ok,notice){
        if(!connectionEditorBusy)return;
        editorDeadline.stop();connectionEditorBusy=false;connectionEditorNotice=notice;
        connectionEditorSettled(ok,notice);
    }
    function settleConnectionEditor(){
        if(!connectionEditorBusy||!editorExitSeen||!editorOutputSeen)return;
        let r=null;try{r=JSON.parse(editorReceipt);}catch(e){}
        if(!editorExitOk||!r||typeof r.ok!=="boolean"){finishConnectionEditor(false,"CONNECTION EDITOR // LAUNCH RECEIPT UNAVAILABLE");return;}
        if(r.ok&&r.state==="started"){finishConnectionEditor(true,"CONNECTION EDITOR PROCESS STARTED // CHECK DESKTOP");return;}
        if(r.ok&&r.state==="handed-off"){finishConnectionEditor(true,"CONNECTION EDITOR ACCEPTED // CHECK DESKTOP");return;}
        if(!r.ok&&r.state==="missing"){finishConnectionEditor(false,"CONNECTION EDITOR NOT INSTALLED");return;}
        if(!r.ok&&r.state==="failed"&&Number.isInteger(r.exitCode)){finishConnectionEditor(false,"CONNECTION EDITOR EXITED ("+r.exitCode+") // NOT OPENED");return;}
        finishConnectionEditor(false,"CONNECTION EDITOR COULD NOT START");
    }
    Timer{id:editorDeadline;interval:3000;repeat:false;onTriggered:{
        if(networkDock.connectionEditorBusy){editorWorker.running=false;networkDock.finishConnectionEditor(false,"CONNECTION EDITOR // RECEIPT TIMED OUT; CHECK DESKTOP");}
    }}
    Process{
        id:editorWorker
        command:["/usr/bin/python3","-B",Quickshell.shellPath("scripts/network/connection_editor_launch.py")]
        stdout:StdioCollector{onStreamFinished:{networkDock.editorReceipt=text;networkDock.editorOutputSeen=true;networkDock.settleConnectionEditor();}}
        onExited:(code,status)=>{networkDock.editorExitOk=code===0&&status===0;networkDock.editorExitSeen=true;networkDock.settleConnectionEditor();}
    }
    readonly property alias wifiActions:wifiOwner
    NetworkWifiActions {
        id:wifiOwner
        backend:Networking
        device:networkDock.wifiObservedDevice
        networks:networkDock.wifiObservedNetworks
        contextActive:networkDock.menuOpen&&networkDock.networkWindow?.selectedMode==="wifi"
    }
    function requestWifiNetwork(network){return wifiOwner.request(network)}
    // Semantic border // follows the live Wi-Fi tier color
    borderEnabled: true
    normalBorderColor: Colors.white

    // Background diagnostic only: no extra commands or polling when enabled.
    readonly property bool bgLagProbeEnabled:
        String(Quickshell.env("POST_APOLLO_UI_LAG_PROBE") || "").trim() === "1"
    property double bgLastPollMs: 0

    // Native NetworkManager observations replace radio/signal CLI polling.
    // The remaining direct probes retain their original measurement meanings.

    // Opt-in freeze isolation only. This suppresses the dock's own subprocess
    // polling without touching NetworkManager, Wi-Fi, Ethernet, or the passive
    // Quickshell.Networking device observer. Defaults to normal polling.
    readonly property bool networkPollPaused:
        String(Quickshell.env("POST_APOLLO_NETWORK_POLL_PAUSED") || "").trim() === "1"

    function reportBgCallback(stage, startedAtMs) {
        const now = Date.now();
        const elapsed = now - startedAtMs;
        if (elapsed >= 25)
            console.warn("SYNTAGMA_BG_PROBE // network " + stage
                         + " synchronous=" + elapsed + "ms tsMs=" + now);
    }

    implicitHeight: 50
    implicitWidth: root.implicitWidth + 8

    // Passive public interface for ApolloHubW. The dock's existing iw
    // observer owns updates; consumers must not launch a second probe.
    // Zero/malformed readings and disconnected Wi-Fi mean unknown speed.
    readonly property real observedWifiLinkMbps: {
        const speed = Number(root.linkSpeed);
        return root.wifiEnabled && root.active
               && isFinite(speed) && speed > 0 && speed <= 100000
               ? speed : -1;
    }

    // U8d // Existing Network dock owns BOTH the nmcli observation and
    // the HTTPS health probe. CPU++ receives only coarse read-only status,
    // never addresses, SSIDs, endpoints, commands or a second Process.
    readonly property var internetHealthSnapshot: ({
        localLinkAvailable: networkInternetHealthProducer.localLinkAvailable === true,
        linkKnownDown: networkInternetHealthProducer.localLinkAvailable !== true
            && networkLinkProducer.linkState
            && ((networkLinkProducer.linkState.wifi || {}).stable==="down"
                || (networkLinkProducer.linkState.ethernet || {}).stable==="down")
            && (networkLinkProducer.linkState.wifi || {}).stable!=="up"
            && (networkLinkProducer.linkState.ethernet || {}).stable!=="up",
        reachability: String(
            (networkInternetHealthProducer.reachabilityState || {}).stable || ""),
        lastSampleMs: Number(
            (networkInternetHealthProducer.reachabilityState || {}).lastSampleMs || 0)
    })

    // Last existing notification-policy observations, not new probes.
    readonly property string tomographWifiLink: networkPollPaused ? "PAUSED"
        : (networkLinkProducer.linkState.wifi || {}).stable || "unknown"
    readonly property string tomographEthernetLink: networkPollPaused ? "PAUSED"
        : (networkLinkProducer.linkState.ethernet || {}).stable || "unknown"
    readonly property string tomographInternetPolicy: networkInternetHealthProducer.localLinkAvailable
        ? (networkInternetHealthProducer.reachabilityState || {}).stable || "unknown"
        : "NO_VERIFIED_LINK"

    // Preserve the historical source-local idle treatment, but energized
    // states use the same single sampled cluster as the neighboring CPU.
    // No duplicate local layer may obscure the active shared halo.
    contentGlowEnabled: energized && sourceLocalGlowAvailable
    contentGlowSource: root
    trackArtworkGlowLocally: true
    readonly property bool idleLocalGlow: sourceLocalGlowAvailable && !energized

    // Modulate shadow COLOR alpha; the source layer never changes opacity.
    readonly property color sampledGlowColor: Qt.rgba(
        networkDock.contentGlowColor.r,
        networkDock.contentGlowColor.g,
        networkDock.contentGlowColor.b,
        networkDock.contentGlowColor.a * networkDock.contentGlowOpacity
    )

    normalContentGlowColor: root.networkGlowColor
    hoverContentGlowColor: normalContentGlowColor
    pressedContentGlowColor: normalContentGlowColor

    normalDockGlowColor: root.networkGlowColor
    hoverDockGlowColor: root.networkGlowColor
    pressedDockGlowColor: root.networkGlowColor

    softGlowIdleOpacity: 0.40
    softGlowHoverOpacity: 0.50
    softGlowPressedOpacity: 0.60

    wideGlowIdleOpacity: 0.07
    wideGlowHoverOpacity: 0.09
    wideGlowPressedOpacity: 0.12

    // Only consumes existing nmcli device scan output; no additional polling.
    NetworkLinkNotificationProducer {
        id: networkLinkProducer
    }

    // Separate slow Internet reachability checks from high-frequency link
    // observations. Both see the same nmcli result; neither changes a link.
    NetworkInternetHealthNotificationProducer {
        id: networkInternetHealthProducer
    }

    // Wait for both exit and stdout completion before accepting a sample.
    // A slow or failed launch must not create an overlapping retry loop.
    component NetworkReadProbe: Scope {
        id: probe
        property var worker: null
        property bool pending: false
        property bool expired: false
        property bool exitSeen: false
        property bool outputSeen: false
        property bool exitOk: false
        property string outputText: ""
        property int requestEpoch: 0
        signal observation(bool ok, string payload, int epoch)

        // Reuse the ordinary worker. Only a failed acquisition retires it,
        // so late events from that object cannot settle a replacement.
        Component {
            id: workerFactory
            Process {
                id: child
                environment: ({ LC_ALL: "C" })
                onExited: function(code, status) {
                    probe.recordExit(child, code, status);
                }
                stdout: StdioCollector {
                    onStreamFinished: probe.recordOutput(child, text)
                }
            }
        }

        function retireStoppedWorker() {
            if (!expired || !worker || worker.running) return false;
            const old = worker;
            worker = null;
            old.destroy();
            expired = false;
            return true;
        }

        function request(argv, epoch) {
            if (expired && !retireStoppedWorker()) return false;
            if (pending || (worker && worker.running)) return false;
            if (!worker) worker = workerFactory.createObject(probe);
            if (!worker) return false;
            pending = true;
            exitSeen = false;
            outputSeen = false;
            exitOk = false;
            outputText = "";
            requestEpoch = epoch;
            worker.exec(argv);
            return true;
        }

        function settle() {
            if (!pending || expired || !exitSeen || !outputSeen) return;
            const payload = outputText;
            const ok = exitOk;
            const epoch = requestEpoch;
            outputText = "";
            pending = false;
            observation(ok, payload, epoch);
        }

        function recordExit(source, code, status) {
            if (source !== worker || !pending || expired) return;
            exitOk = code === 0 && status === 0;
            exitSeen = true;
            settle();
        }

        function recordOutput(source, text) {
            if (source !== worker || !pending || expired) return;
            outputText = String(text || "");
            outputSeen = true;
            settle();
        }

        function expire() {
            if (!pending || expired) return;
            expired = true;
            pending = false;
            outputText = "";
            const epoch = requestEpoch;
            // Stop only the owned read helper, never NetworkManager or a link.
            if (worker && worker.running) worker.running = false;
            observation(false, "", epoch);
        }

        Timer {
            interval: 5000
            repeat: false
            running: probe.pending
            onTriggered: probe.expire()
        }
    }

    RowLayout {
        id: root
        objectName: "networkLinkReadout"

        spacing: 7

        anchors.left: parent.left
        anchors.leftMargin: 4
        anchors.verticalCenter: parent.verticalCenter

        property var wifiDevice: NetworkReadPolicy.preferredDevice(Networking.devices?.values,DeviceType.Wifi)

        property var active: wifiDevice?.networks?.values?.find(n => n.connected === true) ?? null

        readonly property int signalPercent: NetworkReadPolicy.signalPercent(root.wifiEnabled && root.active ? root.active.signalStrength : null)
        readonly property bool signalKnown: root.signalPercent >= 0
        property string linkSpeed: "0"

        readonly property real signal: root.signalPercent / 100

        readonly property bool wifiEnabled: Networking.wifiEnabled === true
        property bool ethernetMode: false

        property var ethernetDevice: NetworkReadPolicy.preferredDevice(Networking.devices?.values,DeviceType.Ethernet)

        property var ethernetActive: ethernetDevice?.networks?.values?.find(n => n.connected === true) ?? null

        property string ethernetName: ""
        property string ethernetSpeed: "0"
        property bool ethernetConnected: false
        property bool ethernetSampleKnown:false

        readonly property bool signalWeak: root.wifiEnabled && !!root.active && root.signalKnown && root.signal < 0.25

        readonly property bool signalLow: root.wifiEnabled && !!root.active && root.signal >= 0.25 && root.signal < 0.50

        readonly property bool signalMedium: root.wifiEnabled && !!root.active && root.signal >= 0.50 && root.signal < 0.75

        readonly property bool signalStrong: root.wifiEnabled && !!root.active && root.signal >= 0.75

        property color networkColor: {
            if (root.ethernetMode)
                return root.ethernetConnected ? Colors.cyan : Colors.white;
            if (!root.wifiEnabled)
                return Colors.white;

            if (!root.active || !root.signalKnown)
                return Colors.white;

            if (root.signal < 0.25)
                return Colors.yellow;

            if (root.signal < 0.50)
                return Colors.orange;

            if (root.signal < 0.75)
                return Colors.cyan;

            return Colors.magenta;
        }

        property color networkGlowColor: {
            if (root.ethernetMode)
                return root.networkColor;
            if (!root.wifiEnabled)
                return Colors.white;

            if (!root.active)
                return Colors.cyan;

            return root.networkColor;
        }

        // =========================================
        // BOUNDED READ-ONLY ACQUISITION
        // =========================================

        readonly property string wifiInterface: wifiDevice ? String(wifiDevice.name || "") : ""
        property int wifiEpoch: 0
        property int ethernetEpoch: 0

        function invalidateWifiSpeed() {
            wifiEpoch += 1;
            linkSpeed = "0";
        }
        onWifiInterfaceChanged: invalidateWifiSpeed()
        onActiveChanged: invalidateWifiSpeed()
        onWifiEnabledChanged: invalidateWifiSpeed()
        onEthernetNameChanged: {
            ethernetEpoch += 1;
            ethernetSpeed = "0";
        }
        onEthernetConnectedChanged: {
            ethernetEpoch += 1;
            ethernetSpeed = "0";
        }

        // Preserve the existing notification producers' raw device-status
        // contract, including uncertain and multi-device states. Do not
        // synthesize nmcli rows from partial native properties.
        NetworkReadProbe {
            id: ethernetProcess
            onObservation: function(ok, payload, epoch) {
                if (!ok || networkDock.networkPollPaused || !payload.trim()) { root.ethernetSampleKnown=false; return; }
                const traceStartMs = networkDock.bgLagProbeEnabled ? Date.now() : 0;
                try {
                    networkLinkProducer.observeDeviceResult(payload);
                    networkInternetHealthProducer.observeDeviceResult(payload);
                    const result = NetworkReadPolicy.ethernetStatus(payload);
                    root.ethernetSampleKnown=true;
                    root.ethernetName = result.name;
                    root.ethernetConnected = result.connected;
                } finally {
                    if (traceStartMs)
                        networkDock.reportBgCallback("device-and-notification-producers", traceStartMs);
                }
            }
        }

        NetworkReadProbe {
            id: wifiLinkProcess
            onObservation: function(ok, payload, epoch) {
                if (epoch !== root.wifiEpoch || networkDock.networkPollPaused
                        || !root.wifiEnabled || !root.active) return;
                root.linkSpeed = ok ? NetworkReadPolicy.wifiRxMbps(payload) : "0";
            }
        }

        NetworkReadProbe {
            id: ethernetSpeedProcess
            onObservation: function(ok, payload, epoch) {
                if (epoch !== root.ethernetEpoch || networkDock.networkPollPaused
                        || !root.ethernetConnected) return;
                root.ethernetSpeed = ok ? NetworkReadPolicy.ethernetMbps(payload) : "0";
            }
        }

        function pollNetwork() {
            if (networkDock.networkPollPaused) return;
            const startedAtMs = networkDock.bgLagProbeEnabled ? Date.now() : 0;
            if (startedAtMs) {
                if (networkDock.bgLastPollMs) {
                    const gap = startedAtMs - networkDock.bgLastPollMs;
                    if (gap >= 3400)
                        console.warn("SYNTAGMA_BG_PROBE // network poll-gap="
                                     + gap + "ms target=2000ms tsMs=" + startedAtMs);
                }
                networkDock.bgLastPollMs = startedAtMs;
            }
            ethernetProcess.request(["nmcli", "-w", "2", "-t", "-f",
                "DEVICE,TYPE,STATE,CONNECTION", "device"], 0);
            if (root.wifiEnabled && root.active && NetworkReadPolicy.validInterface(root.wifiInterface))
                wifiLinkProcess.request(["iw", "dev", root.wifiInterface, "link"], root.wifiEpoch);
            if (root.ethernetConnected && NetworkReadPolicy.validInterface(root.ethernetName))
                ethernetSpeedProcess.request(["ethtool", root.ethernetName], root.ethernetEpoch);
            if (startedAtMs)
                networkDock.reportBgCallback("poll-dispatch", startedAtMs);
        }

        Timer {
            interval: 2000
            running: !networkDock.networkPollPaused
            repeat: true
            triggeredOnStart: true
            onTriggered: root.pollNetwork()
        }

        Component.onCompleted: {
            if (networkDock.networkPollPaused)
                console.warn("SYNTAGMA_BG_PROBE // network module polling PAUSED");
        }

        // =========================================
        // NETWORK ICON
        // =========================================

        Item {
            id: networkIconContainer

            implicitWidth: networkIconRow.implicitWidth
            implicitHeight: networkIconRow.implicitHeight

            Layout.alignment: Qt.AlignVCenter

            RowLayout {
                id: networkIconRow

                spacing: 0

                anchors.fill: parent

                property int iconSize: 20

                // =====================================
                // ETHERNET ECG ICON
                // =====================================

                Item {
                    id: ethernetIcon

                    visible: root.ethernetMode

                    implicitWidth: networkIconRow.iconSize
                    implicitHeight: networkIconRow.iconSize

                    Layout.alignment: Qt.AlignVCenter

                    Canvas {
                        id: ethernetWave
                        objectName: "networkEthernetWave"

                        anchors.fill: parent
                        readonly property bool linkAnimating: visible && root.ethernetMode && root.ethernetConnected
                        readonly property color ink: networkDock.open ? networkDock.foregroundColor : Colors.white
                        onInkChanged: if (visible) requestPaint()

                        property real phase: 0

                        onPaint: {
                            const ctx = getContext("2d");

                            ctx.clearRect(0, 0, width, height);

                            const centerY = height / 2;
                            const amplitude = height * 0.42;

                            ctx.beginPath();

                            for (let x = 0; x <= width; x++) {
                                const t = (x + phase) % width;

                                let y = centerY;

                                if (!root.ethernetConnected) {
                                    y = centerY;
                                } else if (t >= 5 && t < 8) {
                                    y = centerY - amplitude * 0.15;
                                } else if (t >= 8 && t < 10) {
                                    y = centerY - amplitude;
                                } else if (t >= 10 && t < 12) {
                                    y = centerY + amplitude * 0.55;
                                } else if (t >= 12 && t < 15) {
                                    y = centerY;
                                } else if (t >= 15 && t < 19) {
                                    y = centerY - amplitude * 0.25;
                                } else if (t >= 19 && t < 23) {
                                    y = centerY + amplitude * 0.20;
                                }

                                if (x === 0)
                                    ctx.moveTo(x, y);
                                else
                                    ctx.lineTo(x, y);
                            }

                            ctx.strokeStyle = ethernetWave.ink;
                            ctx.lineWidth = 1.5;
                            ctx.stroke();
                        }

                        NumberAnimation on phase {
                            from: 0
                            to: ethernetWave.width
                            duration: 900
                            loops: Animation.Infinite
                            running: ethernetWave.linkAnimating
                        }

                        onPhaseChanged: if (visible) requestPaint()
                        onLinkAnimatingChanged: if (visible) requestPaint()
                        onVisibleChanged: if (visible) requestPaint()
                        onAvailableChanged: if (available && visible) requestPaint()
                    }

                    Text {
                        id: ethernetPulse
                        objectName: "networkEthernetPulse"

                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter

                        text: "•"

                        font.pixelSize: 8
                        color: networkDock.open ? networkDock.foregroundColor : root.ethernetConnected ? Colors.cyan : Colors.white
                        opacity: root.ethernetConnected ? 1 : .38

                        layer.enabled: networkDock.idleLocalGlow

                        layer.effect: DropShadow {
                            horizontalOffset: 0
                            verticalOffset: 0
                            radius: 8
                            samples: 15
                            color: networkDock.open ? networkDock.contentGlowColor : Colors.cyan
                        }
                    }
                }

                NetworkSatelliteIcon {
                    objectName: "networkDockSatellite"
                    overrideInk: networkDock.open
                    foregroundOverride: networkDock.foregroundColor
                    visible: !root.ethernetMode
                    slotSize: networkIconRow.iconSize
                    glyphSize: 18
                    stateName: !root.wifiEnabled ? "off" : !root.active ? "disconnected"
                        : !root.signalKnown ? "unknown" : root.signalWeak ? "weak" : root.signalLow ? "low"
                        : root.signalMedium ? "medium" : root.signalStrong ? "strong" : "disconnected"
                    Layout.alignment: Qt.AlignVCenter
                }
            }

            // Historical, layout-local effect; no detached copies to ghost.
            layer.enabled: networkDock.idleLocalGlow
            layer.effect: DropShadow {
                // Qt provides this layer effect's source and geometry.
                horizontalOffset: 0
                verticalOffset: 0
                radius: networkDock.contentGlowRadius
                samples: networkDock.contentGlowSamples
                color: networkDock.sampledGlowColor
                transparentBorder: true
            }
        }

        // =========================================
        // NETWORK TEXT
        // =========================================

        RowLayout {
            id: networkTextRow

            spacing: 0

            Layout.alignment: Qt.AlignVCenter

            Text {
                id: networkOpen
                objectName: "networkReadoutOpen"

                text: "("

                font.pixelSize: 20
                color: networkDock.open ? networkDock.foregroundColor : Colors.white

                // Structural punctuation glows in its existing text slot.
                layer.enabled: networkDock.idleLocalGlow
                layer.effect: DropShadow {
                    horizontalOffset: 0
                    verticalOffset: 0
                    radius: networkDock.contentGlowRadius
                    samples: networkDock.contentGlowSamples
                    color: networkDock.sampledGlowColor
                    transparentBorder: true
                }
            }

            Text {
                id: networkText
                objectName: "networkSelectedLinkName"

                text: root.ethernetMode ? (root.ethernetConnected ? root.ethernetName : "Disconnected")
                    : !root.wifiEnabled ? "Wi-Fi Off"
                    : root.active ? root.active.name : "Disconnected"

                font.pixelSize: 20

                color: networkDock.open ? networkDock.foregroundColor : root.networkColor

                Layout.preferredWidth: implicitWidth
                Layout.minimumWidth: implicitWidth
                Layout.maximumWidth: implicitWidth

                elide: Text.ElideNone

                layer.enabled: networkDock.idleLocalGlow

                layer.effect: DropShadow {
                    horizontalOffset: 0
                    verticalOffset: 0

                    radius: networkDock.contentGlowRadius
                    samples: networkDock.contentGlowSamples

                    color: networkDock.sampledGlowColor
                }
            }

            Text {
                id: networkClose
                objectName: "networkReadoutClose"

                text: ")"

                font.pixelSize: 20
                color: networkDock.open ? networkDock.foregroundColor : Colors.white

                // Structural punctuation glows in its existing text slot.
                layer.enabled: networkDock.idleLocalGlow
                layer.effect: DropShadow {
                    horizontalOffset: 0
                    verticalOffset: 0
                    radius: networkDock.contentGlowRadius
                    samples: networkDock.contentGlowSamples
                    color: networkDock.sampledGlowColor
                    transparentBorder: true
                }
            }

            // =====================================
            // CENTER-ALIGNED DATA COLUMN
            // =====================================

            ColumnLayout {
                id: networkDataColumn

                spacing: -3

                Layout.alignment: Qt.AlignVCenter

                // Fixed width gives both rows the exact same
                // center point.
                Layout.preferredWidth: 65
                Layout.minimumWidth: 65
                Layout.maximumWidth: 65

                Text {
                    id: networkSignalText
                    objectName: "networkSelectedLinkSignal"

                    text: root.ethernetMode ? (root.ethernetConnected ? "LINK" : "DOWN")
                        : root.signalKnown ? root.signalPercent + "%" : "--"

                    font.pixelSize: 15
                    color: networkDock.open ? networkDock.foregroundColor : Colors.white

                    // Fill the entire column.
                    Layout.fillWidth: true

                    // Center the actual text inside the column.
                    horizontalAlignment: Text.AlignHCenter

                    layer.enabled: networkDock.idleLocalGlow

                    layer.effect: DropShadow {
                        horizontalOffset: 0
                        verticalOffset: 0

                        radius: networkDock.contentGlowRadius
                        samples: networkDock.contentGlowSamples

                        color: networkDock.sampledGlowColor
                    }
                }

                Text {
                    id: networkSpeedText
                    objectName: "networkSelectedLinkSpeed"

                    text: root.ethernetMode
                        ? NetworkReadPolicy.speedLabel(root.ethernetSpeed,root.ethernetConnected)
                        : NetworkReadPolicy.speedLabel(root.linkSpeed,root.wifiEnabled && !!root.active)

                    font.pixelSize: 15
                    color: networkDock.open ? networkDock.foregroundColor : Colors.white

                    // Fill the entire column.
                    Layout.fillWidth: true

                    // Center the actual text inside the column.
                    horizontalAlignment: Text.AlignHCenter

                    layer.enabled: networkDock.idleLocalGlow

                    layer.effect: DropShadow {
                        horizontalOffset: 0
                        verticalOffset: 0

                        radius: networkDock.contentGlowRadius
                        samples: networkDock.contentGlowSamples

                        color: networkDock.sampledGlowColor
                    }
                }
            }
        }
    }

    // =============================================
    // MOUSE
    // =============================================

    onLeftClicked: {
        if(networkWindow)networkWindow.toggleForMode(root.ethernetMode?"ethernet":"wifi");
    }

    onRightClicked: {
        root.ethernetMode = !root.ethernetMode;
    }

}
