import QtQuick
import "../services/tesseract" as TesseractBackend

// File-backed App Control ownership boundary. The caller passes only the
// existing services and callbacks rather than relying on ambient shell IDs.
AppControlW {
    id: appControlWindow
    required property var shellBindings
    property bool firstContentFrame: false

    Connections {
        target: !appControlWindow.firstContentFrame
                ? appControlWindow.contentItem.Window.window : null
        function onFrameSwapped() {
            if (appControlWindow.firstUsefulContentReady&&!appControlWindow.shellBindings.earlyHandoffPending)
                appControlWindow.firstContentFrame = true;
        }
    }

    TesseractBackend.SpatialWidgetRegistration {
        registry: appControlWindow.shellBindings.registry
        owner: appControlWindow
        widgetId: "appcontrol"
        displayName: "APP CONTROL"
    }

    screen: shellBindings.output
    geometryStore: shellBindings.geometryStore??null
    nativeWidgetRegistry: shellBindings.registry
    initialOpenMode: shellBindings.earlyMode
    openSystemSettings: typeof shellBindings.openSystemSettings === "function"
        ? function() { return shellBindings.openSystemSettings(); } : null
    openCamera: typeof shellBindings.openCamera === "function"
        ? function() { return shellBindings.openCamera(); } : null
    openCredenza: typeof shellBindings.openCredenza === "function"
        ? function() { return shellBindings.openCredenza(); } : null
    openDiscord: typeof shellBindings.openDiscord === "function"
        ? function() { return shellBindings.openDiscord(); } : null
    systemTelemetry: shellBindings.telemetry
    hardwareNameplates: shellBindings.nameplates
    fanControl: shellBindings.fan
    relationshipFocusModeActive: shellBindings.relationshipActive
    relationshipFocused: shellBindings.relationshipSelected
    diagnosticCaptureActive: shellBindings.captureActive
    onDiagnosticOpeningStage: function(stage, sequence, elapsedMs, timestampMs) {
        shellBindings.opening(stage, sequence, elapsedMs, timestampMs);
    }
    onDiagnosticKillWorkStage: function(stage, elapsedMs, timestampMs) {
        shellBindings.killWork(stage, elapsedMs, timestampMs);
    }
    onDiagnosticWorkStage: function(stage, elapsedMs, timestampMs) {
        shellBindings.work(stage, elapsedMs, timestampMs);
    }
}
