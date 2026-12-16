// TM2c: curated source definitions only. No runtime objects or execution authority.
// Catalog IDs are Tomograph identifiers, not claims of existing runtime object IDs.
function entries() {
    return [
    {"id":"knowledge-execution","label":"Knowledge Execution","domain":"Knowledge","source":"services/knowledge/KnowledgeExecution.qml","kind":"Shared singleton","owner":"Scribes / Local Knowledge Integration","detail":"On-demand verified local document and SVG retrieval for Syntagma and Soul. Owner-reported activity; manual request accounting; CPU/RAM not measured. No external authorization.","relationships":[{"label":"Projector reader","source":"widgets/PrismKnowledgeReader.qml","marker":"Knowledge.KnowledgeExecution.request(clientId, op, params)"}]},
    {"id":"space-service","label":"Space Weather","domain":"Weather","source":"services/weather/SpaceService.qml","kind":"Shell-owned collector","owner":"shell.qml / spaceService","detail":"Shared four NOAA acquisition streams; shared cache and history stores excluded.","relationships":[{"label":"Shell owner","source":"shell.qml","marker":"SpaceService {"}]},
    {"id":"weather-service","label":"Weather Service","domain":"Weather","source":"services/weather/WeatherService.qml","kind":"Shell-owned collector","owner":"shell.qml / weatherService","detail":"Shared weather, fallback and air-quality acquisition; shared cache and history stores are separate.","relationships":[{"label":"Shell owner","source":"shell.qml","marker":"WeatherService {"}]},
    {"id":"system-telemetry","label":"System Telemetry","domain":"System","source":"services/system/SystemTelemetry.qml","kind":"Shell-owned collector","owner":"shell.qml / sharedSystemTelemetry","detail":"Shared system and thermal acquisition. Resource accounting measures collector work, not total system utilization.","relationships":[{"label":"Shell owner","source":"shell.qml","marker":"SystemTelemetry {"}]},
    {
        "id": "hyper-voice",
        "label": "Hyper Voice",
        "domain": "Speech",
        "source": "services/speech/HyperVoiceService.qml",
        "kind": "Widget-owned",
        "owner": "Cherry / modules/HyperVoice.qml",
        "detail": "On-demand speech synthesis; eSpeak NG subprocess.",
        "relationships": [
            {
                "label": "Cherry",
                "source": "modules/HyperVoice.qml",
                "marker": "Speech.HyperVoiceService {"
            }
        ]
    },
    {
        "id": "process-telemetry",
        "label": "Process Telemetry",
        "domain": "System",
        "source": "services/system/ProcessTelemetry.qml",
        "kind": "Measurement service",
        "owner": "Owner mapping not audited",
        "detail": "Read-only process measurements; not mutation authority.",
        "relationships": [
            {
                "label": "Kill Store",
                "source": "services/kill/KillStore.qml",
                "marker": "ProcessTelemetry {"
            }
        ]
    },
    {
        "id": "cpuplus-diagnostics",
        "label": "CPU++ Diagnostics",
        "domain": "Diagnostics",
        "source": "services/diagnostics/CpuPlusDiagnostics.qml",
        "kind": "Shared singleton",
        "owner": "CPU++ diagnostic session / shell.qml",
        "detail": "Capture and report owner; separate from diagnostic views.",
        "relationships": [
            {
                "label": "Shell diagnostic routing",
                "source": "shell.qml",
                "marker": "CpuPlusDiagnostics.pendingReportView"
            }
        ]
    },
    {
        "id": "spatial-widget-registry",
        "label": "Spatial Widget Registry",
        "domain": "Tesseract",
        "source": "services/tesseract/SpatialWidgetRegistry.qml",
        "kind": "Shell-owned registry",
        "owner": "shell.qml / sharedWidgetRegistry",
        "detail": "Registry of mounted widget registrations; not a service census.",
        "relationships": [
            {
                "label": "Shell registry owner",
                "source": "shell.qml",
                "marker": "TesseractBackend.SpatialWidgetRegistry {"
            }
        ]
    },
    {
        "id": "connections-registry",
        "label": "Connections Registry",
        "domain": "Connections",
        "source": "services/connections/ConnectionsRegistry.qml",
        "kind": "Shared singleton",
        "owner": "Consumers not yet audited",
        "detail": "Aggregates selected connection metadata; not credential authority.",
        "relationships": [
            {
                "label": "CPU++ Connections",
                "source": "widgets/cpuplus/CpuPlusSettingsConnectionsOverviewPane.qml",
                "marker": "ConnectionsRegistry.entry("
            }
        ]
    },
    {
        "id": "apollo-hub-store",
        "label": "Apollo Hub Store",
        "domain": "Hub",
        "source": "services/hub/ApolloHubStore.qml",
        "kind": "Shared singleton",
        "owner": "Consumer mapping not yet audited",
        "detail": "Hub arrangement storage; not live settings or service storage.",
        "relationships": [
            {
                "label": "Apollo Hub",
                "source": "widgets/ApolloHubW.qml",
                "marker": "ApolloHubStore.layoutJson"
            }
        ]
    },
    {
        "id": "apollo-hub-todo-store",
        "label": "To-do Store",
        "domain": "Hub",
        "source": "services/hub/ApolloHubTodoStore.qml",
        "kind": "Shared singleton",
        "owner": "Consumer mapping not yet audited",
        "detail": "Local checklist records; not Hospital assignments or calendar.",
        "relationships": []
    },
    {
        "id": "apollo-hub-notes-store",
        "label": "Notes Store",
        "domain": "Hub",
        "source": "services/hub/ApolloHubNotesStore.qml",
        "kind": "Shared singleton",
        "owner": "Consumer mapping not yet audited",
        "detail": "Local notes and explicitly gated attachment operations.",
        "relationships": []
    },
    {
        "id": "kill-store",
        "label": "Kill Store",
        "domain": "Process control",
        "source": "services/kill/KillStore.qml",
        "kind": "Shared singleton",
        "owner": "Shell / service admission",
        "detail": "Authoritative runtime KILL store; shell owns service admission.",
        "relationships": [
            {
                "label": "App Control",
                "source": "widgets/AppControlW.qml",
                "marker": "KillBackend.KillStore."
            },
            {
                "label": "Shell admission",
                "source": "shell.qml",
                "marker": "KillBackend.KillStore.collectionEnabled = true"
            }
        ]
    },
    {
        "id": "notifications-service",
        "label": "Notifications Service",
        "domain": "Notifications",
        "source": "services/notifications/NotificationsService.qml",
        "kind": "Shared singleton",
        "owner": "Consumer mapping not yet audited",
        "detail": "Notification delivery, active notifications and history.",
        "relationships": [
            {
                "label": "Notifications Hub",
                "source": "widgets/notifications/NotificationsHubW.qml",
                "marker": "NotificationsService.maxHistoryEntries"
            }
        ]
    },
    {
        "id": "alarm-service",
        "label": "Alarm Service",
        "domain": "Time",
        "source": "services/time/AlarmService.qml",
        "kind": "Shared singleton",
        "owner": "Clock alarm owner",
        "detail": "Single Clock alarm owner; real system time.",
        "relationships": [
            {
                "label": "Alarm Pane",
                "source": "widgets/AlarmPane.qml",
                "marker": "AlarmService.ringing"
            }
        ]
    },
    {
        "id": "memory-operation",
        "label": "Memory Operation",
        "domain": "Memory",
        "source": "services/memory/MemoryOperation.qml",
        "kind": "Shared singleton",
        "owner": "Consumer mapping not yet audited",
        "detail": "Transient authorized memory and swap requests; not a privilege store.",
        "relationships": [
            {
                "label": "CPU++ Memory",
                "source": "widgets/cpuplus/CpuPlusMemoryActuatorPane.qml",
                "marker": "MemoryOperation.busy"
            }
        ]
    },
    {
        "id": "favorites-service",
        "label": "Favorites Service",
        "domain": "Favorites",
        "source": "services/favorites/FavoritesService.qml",
        "kind": "Shared singleton",
        "owner": "Consumer mapping not yet audited",
        "detail": "Compatibility membership interface over FavoritesStore.",
        "relationships": []
    },
    {
        "id": "place-registry",
        "label": "Place Registry",
        "domain": "Location",
        "source": "services/location/PlaceRegistry.qml",
        "kind": "Shared singleton",
        "owner": "Consumer mapping not yet audited",
        "detail": "Local writer for Home and temporary Explore context.",
        "relationships": []
    },
    {
        "id": "sound-library-service",
        "label": "Sound Library",
        "domain": "Sounds",
        "source": "services/sounds/SoundLibraryService.qml",
        "kind": "Shared singleton",
        "owner": "Consumer mapping not yet audited",
        "detail": "Shared sound library; explicit user actions invoke bounded host.",
        "relationships": []
    }
];
}
function find(id) {
    return entries().find(row => row.id === id) || null;
}

function domains(rows) {
    return ["ALL"].concat(Array.from(new Set(rows.map(row => row.domain))).sort());
}
function filter(rows, domain) {
    return domain === "ALL" ? rows : rows.filter(row => row.domain === domain);
}
function relationshipText(row) {
    return row.relationships.length ? row.relationships.map(link => link.label + " // " + link.source).join("\n") : "NOT YET AUDITED";
}

// Explicit navigation capabilities, not inferred from service names.
function evidenceLinks(id) {
    const activity = {
        "knowledge-execution":"KNOWLEDGE",
        "space-service":"SPACE","weather-service":"WEATHER","system-telemetry":"SYSTEM","hyper-voice":"VOICE", "process-telemetry":"TELEMETRY",
        "cpuplus-diagnostics":"DIAG", "kill-store":"KILL",
        "memory-operation":"MEMORY", "notifications-service":"NOTIFY", "alarm-service":"ALARM", "apollo-hub-todo-store":"TODO", "apollo-hub-notes-store":"NOTES", "place-registry":"PLACE", "spatial-widget-registry":"SPATIAL", "favorites-service":"FAVORITES", "apollo-hub-store":"HUB", "connections-registry":"CONNECT", "sound-library-service":"SOUND"
    };
    return {
        activity: Object.prototype.hasOwnProperty.call(activity,id) ? activity[id] : "",
        resource: id==="knowledge-execution" ? "knowledge-execution" : id==="kill-store" ? "mini-history-bank" : id==="process-telemetry" ? "process-telemetry" : id==="system-telemetry" ? "system-telemetry" : id==="weather-service" ? "weather-service" : id==="space-service" ? "space-service" : ""
    };
}

 // Display order and coverage describe the curated inventory, not live discovery.
function orderedEntries(rows) {
    return rows.slice().sort((a,b)=>a.label.localeCompare(b.label));
}
function coverage(id) {
    if(id==="tomograph-self")return {activity:true,resources:true,comparison:true};
    const links=evidenceLinks(id);
    return {activity:!!links.activity,resources:!!links.resource,comparison:id==="knowledge-execution"||id==="process-telemetry"||id==="system-telemetry"||id==="weather-service"||id==="space-service"};
}
function coverageSummary(rows) {
    return {catalogued:rows.length,activity:rows.filter(r=>coverage(r.id).activity).length,
        resources:rows.filter(r=>coverage(r.id).resources).length,
        comparison:rows.filter(r=>coverage(r.id).comparison).length,totalServices:null};
}
