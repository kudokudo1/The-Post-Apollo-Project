// TM2a: curated source definitions only. No runtime objects or execution authority.
// Catalog IDs are Tomograph identifiers, not claims of existing runtime object IDs.
function entries() {
    return [
    {
        "id": "hyper-voice",
        "label": "Hyper Voice",
        "domain": "Speech",
        "source": "services/speech/HyperVoiceService.qml",
        "kind": "Widget-owned",
        "owner": "Cherry / modules/HyperVoice.qml",
        "detail": "On-demand speech synthesis; eSpeak NG subprocess."
    },
    {
        "id": "process-telemetry",
        "label": "Process Telemetry",
        "domain": "System",
        "source": "services/system/ProcessTelemetry.qml",
        "kind": "Measurement service",
        "owner": "Owner mapping not audited",
        "detail": "Read-only process measurements; not mutation authority."
    },
    {
        "id": "cpuplus-diagnostics",
        "label": "CPU++ Diagnostics",
        "domain": "Diagnostics",
        "source": "services/diagnostics/CpuPlusDiagnostics.qml",
        "kind": "Shared singleton",
        "owner": "CPU++ diagnostic session / shell.qml",
        "detail": "Capture and report owner; separate from diagnostic views."
    },
    {
        "id": "spatial-widget-registry",
        "label": "Spatial Widget Registry",
        "domain": "Tesseract",
        "source": "services/tesseract/SpatialWidgetRegistry.qml",
        "kind": "Shell-owned registry",
        "owner": "shell.qml / sharedWidgetRegistry",
        "detail": "Registry of mounted widget registrations; not a service census."
    },
    {
        "id": "connections-registry",
        "label": "Connections Registry",
        "domain": "Connections",
        "source": "services/connections/ConnectionsRegistry.qml",
        "kind": "Shared singleton",
        "owner": "Consumers not yet audited",
        "detail": "Aggregates selected connection metadata; not credential authority."
    }
];
}
function find(id) {
    return entries().find(row => row.id === id) || null;
}
