import QtQuick
import Quickshell
import Quickshell.Io
import "../components"

Item {
    id: strip
    required property bool monitoring
    property string epoch: ""
    property string gestureEpoch: ""
    property int gain: -1
    property string operation: ""
    property string note: "VERIFYING OWNER"
    readonly property bool available: monitoring && epoch.length === 32 && gain >= 0 && !command.running

    function gainCommand(operation) {
        const args = ["/usr/bin/python3", "-B",
            Quickshell.shellPath("scripts/media/media_controller_cli.py")];
        if (Quickshell.env("POST_APOLLO_HIFI_DECK_OWNED") === "1")
            args.push("--owned-hifi");
        args.push(operation);
        return args;
    }

    function refresh() {
        if (!monitoring || command.running)
            return;
        operation = "read";
        command.exec(gainCommand("hifi-gain-read"));
    }
    function setGain(value) {
        if (!available || !Number.isInteger(value) || value < 0 || value > 100 || value === gain
                || (scale.stepGestureActive && strip.gestureEpoch !== epoch))
            return;
        operation = "set";
        command.exec(gainCommand("hifi-gain-set").concat([epoch, String(value)]));
    }
    Component.onCompleted: refresh()
    onMonitoringChanged: {
        if (monitoring) refresh();
        else {
            epoch = "";
            gain = -1;
            command.running = false;
        }
    }

    Process {
        id: command
        stdout: StdioCollector {
            onStreamFinished: {
                if (!strip.monitoring) return;
                try {
                    const result = JSON.parse(text);
                    const current = result && result.ok && result.result;
                    if (!current || !/^[0-9a-f]{32}$/.test(current.epoch)
                            || !Number.isInteger(current.percent) || current.percent < 0 || current.percent > 100
                            || (strip.operation === "set" && current.epoch !== strip.epoch))
                        throw Error("unverified");
                    strip.epoch = current.epoch;
                    strip.gain = current.percent;
                    strip.note = "OWNED GAIN";
                } catch (_) {
                    strip.epoch = "";
                    strip.gain = -1;
                    strip.note = "OWNER UNAVAILABLE";
                }
            }
        }
    }

    GohuText {
        id: icon
        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        height: 28
        text: "♫"
        font.pixelSize: 22
        color: Colors.cyan
    }
    GohuText {
        id: title
        anchors.top: icon.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        text: "HI-FI DECK"
        color: Colors.white
    }
    GohuText {
        id: status
        anchors.top: title.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        text: strip.note
        color: Colors.cyan
        font.pixelSize: 9
    }
    SelectorSlider {
        id: scale
        objectName: "hifi-owned-volume-fader"
        anchors.top: status.bottom
        anchors.topMargin: 5
        anchors.bottom: refreshButton.top
        anchors.bottomMargin: 5
        anchors.horizontalCenter: parent.horizontalCenter
        width: 39
        selectorProfile: "step"
        compactVerticalStep: true
        responsiveHardware: true
        enabledSlider: strip.available
        currentValue: Math.max(0, strip.gain)
        minimumValue: 0
        maximumValue: 100
        Accessible.name: "Dedicated Hi-Fi Deck volume"
        onStepGestureActiveChanged: strip.gestureEpoch = stepGestureActive ? strip.epoch : ""
        onValueRequested: value => strip.setGain(value)
    }
    ActionButton {
        id: refreshButton
        objectName: "hifi-owned-refresh"
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        width: 86
        height: 25
        label: strip.gain < 0 ? "VERIFY" : strip.gain + "% // SYNC"
        labelPixelSize: 9
        accentColor: Colors.cyan
        available: strip.monitoring && !command.running
        Accessible.name: "Verify the dedicated Hi-Fi owner and current gain"
        onLeftClicked: strip.refresh()
    }
}
