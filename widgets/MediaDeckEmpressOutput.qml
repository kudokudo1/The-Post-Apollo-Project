import QtQuick
import QtQuick.Controls.Basic as Controls
import Quickshell
import Quickshell.Io
import "../components"
import "../services/media/MprisExactStreamSelection.js" as Exact

Controls.Popup {
    id: output
    objectName: "mediaDeckEmpressOutputPicker"
    required property string selectedStream
    required property string streamContext
    width: parent.width
    height: Math.min(216, Math.max(102, 66 + choices.length * 27))
    y: -height - 5
    padding: 7
    focus: true
    closePolicy: Controls.Popup.CloseOnEscape | Controls.Popup.CloseOnPressOutside
    background: Rectangle { color: Colors.dark; border.color: Colors.cyan }

    readonly property bool available: !!selectedStream && !!streamContext
    readonly property string context: available ? JSON.stringify([selectedStream, streamContext]) : ""
    readonly property var currentDevice: choices.find(device => device.serial === current) ?? null
    property var choices: []
    property string current: ""
    property string chosen: ""
    property string restoreKey: ""
    property string notice: ""
    property string remember: "unknown"
    property string operationContext: ""
    property bool changing: false

    function openForStream() {
        if (!available || worker.running) return false;
        open();
        return true;
    }
    function inspect() {
        if (!context || worker.running) return;
        choices = [];
        current = chosen = restoreKey = "";
        notice = "CHECKING OUTPUTS";
        remember = "unknown";
        operationContext = context;
        changing = false;
        worker.exec(["/usr/bin/python3", "-B", Quickshell.shellPath("scripts/audio/empress_stream_output.py"),
                     "--source", selectedStream]);
    }
    function confirm() {
        if (!opened || worker.running || !context || context !== operationContext
                || !current || !chosen || !restoreKey || chosen === current
                || !choices.some(device => device.serial === chosen)) return false;
        changing = true;
        notice = "MOVING THIS STREAM";
        worker.exec(["/usr/bin/python3", "-B", Quickshell.shellPath("scripts/audio/empress_stream_output.py"),
                     "--source", selectedStream, "--target", chosen, "--expect", current,
                     "--restore-key", restoreKey]);
        return true;
    }

    onOpened: inspect()
    onContextChanged: if (opened && operationContext !== context) {
        close();
        worker.running = false;
    }
    Process {
        id: worker
        stdout: SplitParser {
            onRead: line => {
                if (!output.opened || output.context !== output.operationContext) return;
                try {
                    const result = JSON.parse(line);
                    if (!output.changing && result.state === "choices" && Exact.serial(result.current)
                            && Array.isArray(result.devices) && typeof result.restoreKey === "string"
                            && result.restoreKey.length > 0 && result.restoreKey.length < 150) {
                        output.current = result.current;
                        output.restoreKey = result.restoreKey;
                        output.remember = String(result.remember || "unknown");
                        output.choices = result.devices.filter(device => Exact.serial(device.serial)
                            && typeof device.name === "string");
                        output.notice = output.choices.length ? "" : "NO VERIFIED DEVICE CHOICES";
                    } else if (output.changing && result.state === "moved" && result.current === output.chosen) {
                        output.current = result.current;
                        output.chosen = "";
                        output.remember = String(result.remember || "unknown");
                        output.notice = output.remember === "enabled" ? "STREAM OUTPUT MOVED"
                            : "MOVED / REOPEN NOT GUARANTEED";
                    } else if (result.state === "failed" && typeof result.reason === "string") {
                        output.current = output.chosen = "";
                        output.notice = result.reason;
                    }
                } catch (_) {}
            }
        }
        onExited: (code, status) => {
            if (output.opened && output.context === output.operationContext && (code || status)
                    && ["MOVING THIS STREAM", "CHECKING OUTPUTS"].includes(output.notice))
                output.notice = "OUTPUT CONTROL UNAVAILABLE";
            output.changing = false;
        }
    }
    contentItem: Column {
        spacing: 4
        GohuText {
            width: parent.width
            text: "SELECTED STREAM / OUTPUT DEVICE"
            font.pixelSize: 9
            color: Colors.cyan
            elide: Text.ElideRight
        }
        GohuText {
            width: parent.width
            text: output.notice || ("CURRENT / " + (output.currentDevice?.name ?? "ANOTHER OUTPUT"))
            font.pixelSize: 9
            color: Colors.orange
            elide: Text.ElideRight
            Accessible.name: text
        }
        ListView {
            id: list
            width: parent.width
            height: Math.max(17, parent.height - y - confirmKey.height - 4)
            model: output.choices
            spacing: 2
            clip: true
            delegate: ActionButton {
                required property var modelData
                width: list.width
                height: 25
                labelPixelSize: 9
                label: modelData.name + (modelData.serial === output.current ? " / CURRENT" : "")
                selected: modelData.serial === output.chosen
                available: !!output.current && !worker.running && modelData.serial !== output.current
                onTriggered: output.chosen = modelData.serial
            }
        }
        ActionButton {
            id: confirmKey
            objectName: "mediaDeckEmpressOutputConfirm"
            width: parent.width
            height: 23
            label: "MOVE SELECTED STREAM"
            labelPixelSize: 9
            available: !!output.chosen && !!output.current && output.context === output.operationContext && !worker.running
            Accessible.description: "Moves only the chosen playback stream. The system may remember the output for this app; the computer’s default is unchanged."
            onTriggered: output.confirm()
        }
    }
}
