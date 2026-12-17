import QtQuick
import "../services/tesseract" as TesseractBackend

// File-backed App Control ownership boundary. The caller passes only the
// existing services and callbacks rather than relying on ambient shell IDs.
AppControlW {
    id: appControlWindow
    required property var shellBindings

    TesseractBackend.SpatialWidgetRegistration {
        registry: appControlWindow.shellBindings.registry
        owner: appControlWindow
        widgetId: "appcontrol"
        displayName: "APP CONTROL"
    }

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
