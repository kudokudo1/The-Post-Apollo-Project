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
    // Semantic border // follows the live Wi-Fi tier color
    borderEnabled: true
    normalBorderColor: root.networkGlowColor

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

    contentGlowEnabled: false

    // Modulate shadow COLOR alpha; the source layer never changes opacity.
    readonly property color sampledGlowColor: Qt.rgba(
        root.networkGlowColor.r,
        root.networkGlowColor.g,
        root.networkGlowColor.b,
        root.networkGlowColor.a * networkDock.contentGlowOpacity
    )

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

        spacing: 7

        anchors.left: parent.left
        anchors.leftMargin: 4
        anchors.verticalCenter: parent.verticalCenter

        property var wifiDevice: Networking.devices.values.find(d => d.type === DeviceType.Wifi)

        property var active: wifiDevice ? wifiDevice.networks.values.find(n => n.connected) : null

        readonly property int signalPercent: NetworkReadPolicy.signalPercent(root.active ? root.active.signalStrength : null)
        property string linkSpeed: "0"

        readonly property real signal: root.signalPercent / 100

        readonly property bool wifiEnabled: Networking.wifiEnabled === true
        property bool ethernetMode: false

        property var ethernetDevice: Networking.devices.values.find(d => d.type === DeviceType.Ethernet)

        property var ethernetActive: ethernetDevice ? ethernetDevice.networks.values.find(n => n.connected) : null

        property string ethernetName: ""
        property string ethernetSpeed: "0"
        property bool ethernetConnected: false

        readonly property bool signalWeak: root.wifiEnabled && root.active && root.signal < 0.25

        readonly property bool signalLow: root.wifiEnabled && root.active && root.signal >= 0.25 && root.signal < 0.50

        readonly property bool signalMedium: root.wifiEnabled && root.active && root.signal >= 0.50 && root.signal < 0.75

        readonly property bool signalStrong: root.wifiEnabled && root.active && root.signal >= 0.75

        property color networkColor: {
            if (!root.wifiEnabled)
                return Colors.white;

            if (!root.active)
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
                if (!ok || networkDock.networkPollPaused || !payload.trim()) return;
                const traceStartMs = networkDock.bgLagProbeEnabled ? Date.now() : 0;
                try {
                    networkLinkProducer.observeDeviceResult(payload);
                    networkInternetHealthProducer.observeDeviceResult(payload);
                    const result = NetworkReadPolicy.ethernetStatus(payload);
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

                        anchors.fill: parent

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

                                if (t >= 5 && t < 8) {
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

                            ctx.strokeStyle = Colors.white;
                            ctx.lineWidth = 1.5;
                            ctx.stroke();
                        }

                        NumberAnimation on phase {
                            from: 0
                            to: ethernetWave.width
                            duration: 900
                            loops: Animation.Infinite
                        }

                        onPhaseChanged: {
                            requestPaint();
                        }
                    }

                    Text {
                        id: ethernetPulse

                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter

                        text: "•"

                        font.pixelSize: 8
                        color: Colors.cyan

                        layer.enabled: true

                        layer.effect: DropShadow {
                            horizontalOffset: 0
                            verticalOffset: 0
                            radius: 8
                            samples: 15
                            color: Colors.cyan
                        }
                    }
                }

                // =====================================
                // WIFI OFF
                // =====================================

                Item {
                    id: wifiOffIcon

                    visible: !root.ethernetMode && !root.wifiEnabled

                    // The offline star composition is wider than the normal
                    // icon slot. Let the slot grow around the actual glyphs
                    // instead of letting them paint outside the module.
                    implicitWidth: Math.max(networkIconRow.iconSize, wifiOffText.implicitWidth + 4)
                    implicitHeight: networkIconRow.iconSize

                    Layout.alignment: Qt.AlignVCenter

                    Text {
                        id: wifiOffText

                        anchors.centerIn: parent

                        text: "° ๋࣭ ⭑⋆.°"

                        font.pixelSize: 15
                        color: Colors.white
                    }
                }

                // =====================================
                // DISCONNECTED
                // =====================================

                Item {
                    id: disconnectedIcon

                    visible: !root.ethernetMode && root.wifiEnabled && !root.active

                    implicitWidth: networkIconRow.iconSize
                    implicitHeight: networkIconRow.iconSize

                    Layout.alignment: Qt.AlignVCenter

                    Text {
                        anchors.centerIn: parent

                        text: "🛰"

                        font.pixelSize: 18
                        color: Colors.white
                    }
                }

                // =====================================
                // WEAK
                // =====================================

                Item {
                    id: weakSignalIcon

                    visible: !root.ethernetMode && root.signalWeak

                    implicitWidth: networkIconRow.iconSize
                    implicitHeight: networkIconRow.iconSize

                    Layout.alignment: Qt.AlignVCenter

                    Text {
                        anchors.centerIn: parent

                        text: "🛰"

                        font.pixelSize: 18
                        color: Colors.cyan
                    }
                }

                // =====================================
                // LOW
                // =====================================

                Item {
                    id: lowSignalIcon

                    visible: !root.ethernetMode && root.signalLow

                    implicitWidth: lowSignalRow.implicitWidth
                    implicitHeight: networkIconRow.iconSize

                    Layout.alignment: Qt.AlignVCenter

                    RowLayout {
                        id: lowSignalRow

                        anchors.centerIn: parent

                        spacing: 0

                        Text {
                            text: "˓"
                            font.pixelSize: 18
                            color: Colors.white
                        }

                        Text {
                            text: "🛰"
                            font.pixelSize: 18
                            color: Colors.cyan
                        }

                        Text {
                            text: "˒"
                            font.pixelSize: 18
                            color: Colors.white
                        }
                    }
                }

                // =====================================
                // MEDIUM
                // =====================================

                Item {
                    id: mediumSignalIcon

                    visible: !root.ethernetMode && root.signalMedium

                    implicitWidth: mediumSignalRow.implicitWidth
                    implicitHeight: networkIconRow.iconSize

                    Layout.alignment: Qt.AlignVCenter

                    RowLayout {
                        id: mediumSignalRow

                        anchors.centerIn: parent

                        spacing: 0

                        Text {
                            text: "("
                            font.pixelSize: 18
                            color: Colors.white
                        }

                        Text {
                            text: "˓"
                            font.pixelSize: 18
                            color: Colors.white
                        }

                        Text {
                            text: "🛰"
                            font.pixelSize: 18
                            color: Colors.cyan
                        }

                        Text {
                            text: "˒"
                            font.pixelSize: 18
                            color: Colors.white
                        }

                        Text {
                            text: ")"
                            font.pixelSize: 18
                            color: Colors.white
                        }
                    }
                }

                // =====================================
                // STRONG
                // =====================================

                Item {
                    id: strongSignalIcon

                    visible: !root.ethernetMode && root.signalStrong

                    implicitWidth: strongSignalRow.implicitWidth
                    implicitHeight: networkIconRow.iconSize

                    Layout.alignment: Qt.AlignVCenter

                    RowLayout {
                        id: strongSignalRow

                        anchors.centerIn: parent

                        spacing: 0

                        Text {
                            text: "("
                            font.pixelSize: 18
                            color: Colors.white
                        }

                        Text {
                            text: "﹙"
                            font.pixelSize: 18
                            color: Colors.white
                        }

                        Text {
                            text: "˓"
                            font.pixelSize: 18
                            color: Colors.white
                        }

                        Text {
                            text: "🛰"
                            font.pixelSize: 18
                            color: Colors.cyan
                        }

                        Text {
                            text: "˒"
                            font.pixelSize: 18
                            color: Colors.white
                        }

                        Text {
                            text: "﹚"
                            font.pixelSize: 18
                            color: Colors.white
                        }

                        Text {
                            text: ")"
                            font.pixelSize: 18
                            color: Colors.white
                        }
                    }
                }
            }

            // Historical, layout-local effect; no detached copies to ghost.
            layer.enabled: true
            layer.effect: DropShadow {
                anchors.fill: networkIconRow
                source: networkIconRow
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

                text: "("

                font.pixelSize: 20
                color: Colors.white

                // Structural punctuation glows in its existing text slot.
                layer.enabled: true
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

                text: root.active ? root.active.name : "Disconnected"

                font.pixelSize: 20

                color: root.networkColor

                Layout.preferredWidth: implicitWidth
                Layout.minimumWidth: implicitWidth
                Layout.maximumWidth: implicitWidth

                elide: Text.ElideNone

                layer.enabled: true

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

                text: ")"

                font.pixelSize: 20
                color: Colors.white

                // Structural punctuation glows in its existing text slot.
                layer.enabled: true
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

                    text: root.signalPercent + "%"

                    font.pixelSize: 15
                    color: Colors.white

                    // Fill the entire column.
                    Layout.fillWidth: true

                    // Center the actual text inside the column.
                    horizontalAlignment: Text.AlignHCenter

                    layer.enabled: true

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

                    text: root.linkSpeed + " Mb/s"

                    font.pixelSize: 15
                    color: Colors.white

                    // Fill the entire column.
                    Layout.fillWidth: true

                    // Center the actual text inside the column.
                    horizontalAlignment: Text.AlignHCenter

                    layer.enabled: true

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
        Quickshell.execDetached(["nm-connection-editor"]);
    }

    onRightClicked: {
        root.ethernetMode = !root.ethernetMode;
    }

}
