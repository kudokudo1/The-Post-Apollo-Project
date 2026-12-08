// TM2b: curated source definitions only. No runtime objects or execution authority.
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
    },
    {
        "id": "apollo-hub-store",
        "label": "Apollo Hub Store",
        "domain": "Hub",
        "source": "services/hub/ApolloHubStore.qml",
        "kind": "Shared singleton",
        "owner": "Consumer mapping not yet audited",
        "detail": "Hub arrangement storage; not live settings or service storage."
    },
    {
        "id": "apollo-hub-todo-store",
        "label": "To-do Store",
        "domain": "Hub",
        "source": "services/hub/ApolloHubTodoStore.qml",
        "kind": "Shared singleton",
        "owner": "Consumer mapping not yet audited",
        "detail": "Local checklist records; not Hospital assignments or calendar."
    },
    {
        "id": "apollo-hub-notes-store",
        "label": "Notes Store",
        "domain": "Hub",
        "source": "services/hub/ApolloHubNotesStore.qml",
        "kind": "Shared singleton",
        "owner": "Consumer mapping not yet audited",
        "detail": "Local notes and explicitly gated attachment operations."
    },
    {
        "id": "kill-store",
        "label": "Kill Store",
        "domain": "Process control",
        "source": "services/kill/KillStore.qml",
        "kind": "Shared singleton",
        "owner": "Shell / service admission",
        "detail": "Authoritative runtime KILL store; shell owns service admission."
    },
    {
        "id": "notifications-service",
        "label": "Notifications Service",
        "domain": "Notifications",
        "source": "services/notifications/NotificationsService.qml",
        "kind": "Shared singleton",
        "owner": "Consumer mapping not yet audited",
        "detail": "Notification delivery, active notifications and history."
    },
    {
        "id": "alarm-service",
        "label": "Alarm Service",
        "domain": "Time",
        "source": "services/time/AlarmService.qml",
        "kind": "Shared singleton",
        "owner": "Clock alarm owner",
        "detail": "Single Clock alarm owner; real system time."
    },
    {
        "id": "memory-operation",
        "label": "Memory Operation",
        "domain": "Memory",
        "source": "services/memory/MemoryOperation.qml",
        "kind": "Shared singleton",
        "owner": "Consumer mapping not yet audited",
        "detail": "Transient authorized memory and swap requests; not a privilege store."
    },
    {
        "id": "favorites-service",
        "label": "Favorites Service",
        "domain": "Favorites",
        "source": "services/favorites/FavoritesService.qml",
        "kind": "Shared singleton",
        "owner": "Consumer mapping not yet audited",
        "detail": "Compatibility membership interface over FavoritesStore."
    },
    {
        "id": "place-registry",
        "label": "Place Registry",
        "domain": "Location",
        "source": "services/location/PlaceRegistry.qml",
        "kind": "Shared singleton",
        "owner": "Consumer mapping not yet audited",
        "detail": "Local writer for Home and temporary Explore context."
    },
    {
        "id": "sound-library-service",
        "label": "Sound Library",
        "domain": "Sounds",
        "source": "services/sounds/SoundLibraryService.qml",
        "kind": "Shared singleton",
        "owner": "Consumer mapping not yet audited",
        "detail": "Shared sound library; explicit user actions invoke bounded host."
    }
];
}
function find(id) {
    return entries().find(row => row.id === id) || null;
}
