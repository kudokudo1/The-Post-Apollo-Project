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
        "detail": "On-demand speech synthesis owner; engine selection is outside this observation.",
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
        "label": "APOLLO CONSOLE Diagnostics",
        "domain": "Diagnostics",
        "source": "services/diagnostics/CpuPlusDiagnostics.qml",
        "kind": "Shared singleton",
        "owner": "APOLLO CONSOLE diagnostic session / shell.qml",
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
                "label": "APOLLO CONSOLE Connections",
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
                "label": "APOLLO CONSOLE Memory",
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
    },
    {"id":"cherry-development-runtime","label":"Cherry Development Runtime","domain":"Forest","source":"services/forest/ForestRuntimeProcess.qml","kind":"Widget-owned loader","owner":"Cherry / developmentRuntimeLoader","detail":"Cherry development runtime mount and reported lifecycle only. Other Forest instances and resource usage are not observed.","relationships":[{"label":"Cherry development loader","source":"modules/HyperVoice.qml","marker":"id: developmentRuntimeLoader"},{"label":"Shell scalar observation","source":"shell.qml","marker":"cherryRuntimeOutcome: hyperVoiceReader.tomographCherryRuntimeOutcome"}]},
    {"id":"hyper-voice-session","label":"Hyper Voice Session","domain":"Speech","source":"services/speech/HyperVoiceSession.qml","kind":"Widget-owned","owner":"Cherry / voiceSession","detail":"Conversational audio interaction phase only. No transcript, original request or provider authority.","relationships":[{"label":"Cherry session","source":"modules/HyperVoice.qml","marker":"Speech.HyperVoiceSession {"},{"label":"Shell scalar observation","source":"shell.qml","marker":"voiceSessionPhase: hyperVoiceReader.tomographVoiceSessionPhase"}]},
    {"id":"hyper-voice-mode-coordinator","label":"Hyper Voice Modes","domain":"Speech","source":"services/speech/HyperVoiceModeCoordinator.qml","kind":"Widget-owned","owner":"Cherry / compactAudioCoordinator","detail":"Reported TALK, TRANSCRIBE, READ or coordination transition; not an audio lease or proof of playback.","relationships":[{"label":"Cherry coordinator","source":"modules/HyperVoice.qml","marker":"Speech.HyperVoiceModeCoordinator {"},{"label":"Shell scalar observation","source":"shell.qml","marker":"voiceCoordinatorState: hyperVoiceReader.tomographVoiceCoordinatorState"}]},
    {"id":"weather-radio-owner","label":"Weather Radio","domain":"Media","source":"services/media/WeatherRadioOwner.qml","kind":"Widget-owned","owner":"Weather Station / ownedWeatherRadio","detail":"Reports owner phase, operation busy flag, and bounded deck state. No station metadata, peer or proof of audible output.","relationships":[{"label":"Weather Station owner","source":"widgets/weather/WeatherStationW.qml","marker":"MediaServices.WeatherRadioOwner { id: ownedWeatherRadio }"},{"label":"Deck view","source":"shell.qml","marker":"weatherRadioStatus: weatherStationWindow.weatherRadioStatus"}]},
    {"id":"hub-application-audio","label":"Hub Application Audio","domain":"Audio","source":"services/audio/ApplicationAudioService.qml","kind":"Shell-owned instance","owner":"shell.qml / team6AudioOwner","detail":"Existing Hub audio-owner refresh/loading flag only. Other instances, stream identities, audio contents and resource measurements are outside this observation.","relationships":[{"label":"Shell owner","source":"shell.qml","marker":"id: team6AudioOwner"},{"label":"Hub stream gate","source":"shell.qml","marker":"audioOwner: team6AudioOwner"}]},
    {"id":"connections-broker","label":"Connections Broker","domain":"Connections","source":"services/connections/ConnectionsBroker.qml","kind":"Shared singleton","owner":"ConnectionsBroker / ConnectionsRegistry status projection","detail":"Registry-reported capability-probe status only. No credential contents, unlock, authorization, grant or new probe.","relationships":[{"label":"Registry status publisher","source":"services/connections/ConnectionsRegistry.qml","marker":"onTomographBrokerStatusChanged: publishTomographBrokerStatus()"},{"label":"Registry consumer","source":"services/connections/ConnectionsRegistry.qml","marker":"tasksProviderStatus: ConnectionsBroker.status"},{"label":"Shell passive report","source":"shell.qml","marker":"connectionsBrokerStatus: TomographReports.OwnerReports.brokerStatus"}]},
    {"id":"git-journal-client","label":"Git Journal Client","domain":"Git","source":"services/git/GitJournalClient.qml","kind":"Widget-owned","owner":"GitW / operationJournalService","detail":"Current Git widget journal availability and requested load only. NOT MOUNTED does not imply other Git operations have stopped; requested load does not establish successful or durable read/write.","relationships":[{"label":"Git widget journal client","source":"widgets/GitW.qml","marker":"id: operationJournalService"},{"label":"Shell lazy-owner scalar observation","source":"shell.qml","marker":"gitJournalState: gitHost.window ? gitHost.window.tomographJournalState : \"NOT_MOUNTED\""}]},
    {"id":"widget-geometry-store","label":"Widget Geometry Store","domain":"Tesseract","source":"services/tesseract/WidgetGeometryStore.qml","kind":"Shell-owned instance","owner":"shell.qml / widgetGeometryStore","detail":"Already-owned storage state only. No positions, display identities, or geometry write requests.","relationships":[{"label":"Shell geometry owner","source":"shell.qml","marker":"TesseractBackend.WidgetGeometryStore { id: widgetGeometryStore }"},{"label":"Shell scalar observation","source":"shell.qml","marker":"widgetGeometryStorage: widgetGeometryStore.storageState"}]},
    {"id":"sway-output-observer","label":"Sway Output Observer","domain":"Tesseract","source":"services/tesseract/SwayOutputObserver.qml","kind":"Shell-owned instance","owner":"shell.qml / swayOutputObserver","detail":"Already-owned output observation state only. No output names, measurements, new sampling, or claim of live placement.","relationships":[{"label":"Shell output observer","source":"shell.qml","marker":"TesseractBackend.SwayOutputObserver { id: swayOutputObserver }"},{"label":"Projector consumer","source":"shell.qml","marker":"outputObserver: swayOutputObserver"}]},
    {"id":"weather-cache-store","label":"Weather Cache Store","domain":"Weather","source":"services/weather/WeatherPersistentCacheStore.qml","kind":"Shell-owned instance","owner":"shell.qml / weatherPersistentCache","detail":"The existing persistent weather cache's storage state; not a live provider request or record contents.","relationships":[{"label":"Shell owner","source":"shell.qml","marker":"id: weatherPersistentCache"},{"label":"Shell scalar observation","source":"shell.qml","marker":"weatherCacheStorage: weatherPersistentCache.storageState"}]},
    {"id":"weather-place-cache-store","label":"Weather Place Cache Store","domain":"Weather","source":"services/weather/WeatherPlaceCacheStore.qml","kind":"Shell-owned instance","owner":"shell.qml / weatherPlaceCache","detail":"The existing per-place cache's storage state; no coordinates or location records.","relationships":[{"label":"Shell owner","source":"shell.qml","marker":"id: weatherPlaceCache"},{"label":"Shell scalar observation","source":"shell.qml","marker":"weatherPlaceCacheStorage: weatherPlaceCache.storageState"}]},
    {"id":"weather-history-store","label":"Weather History Store","domain":"Weather","source":"services/weather/WeatherLiveHistoryStore.qml","kind":"Shell-owned instance","owner":"shell.qml / weatherLiveHistory","detail":"The bounded live-history writer's storage state; no weather observations or historical payloads.","relationships":[{"label":"Shell owner","source":"shell.qml","marker":"id: weatherLiveHistory"},{"label":"Shell scalar observation","source":"shell.qml","marker":"weatherHistoryStorage: weatherLiveHistory.storageState"}]},
    {"id":"weather-event-archive-store","label":"Weather Event Archive","domain":"Weather","source":"services/weather/WeatherEventArchiveStore.qml","kind":"Shell-owned instance","owner":"shell.qml / weatherEventArchive","detail":"The Weather event archive's storage state; no events, identifiers or records.","relationships":[{"label":"Shell owner","source":"shell.qml","marker":"id: weatherEventArchive"},{"label":"Shell scalar observation","source":"shell.qml","marker":"weatherEventArchiveStorage: weatherEventArchive.storageState"}]},
    {"id":"sway-display-settings","label":"Sway Display Settings","domain":"Display","source":"services/display/SwayDisplaySettings.qml","kind":"Shell-owned instance","owner":"shell.qml / swayDisplaySettings","detail":"Existing display settings operation busy flag; no display data or action.","relationships":[{"label":"Shell scalar observation","source":"shell.qml","marker":"displaySettingsBusy: swayDisplaySettings.busy"}]},
    {"id":"software-update-offers","label":"Software Update Offers","domain":"Notifications","source":"services/notifications/SoftwareUpdateOfferNotificationProducer.qml","kind":"Shell-owned instance","owner":"shell.qml / softwareUpdateOffers","detail":"Existing offer scan/defer child activity only; no offer tokens, packages or update action.","relationships":[{"label":"Shell scalar observation","source":"shell.qml","marker":"updateOfferActivity: softwareUpdateOffers.tomographActivity"}]},
    {"id":"task-production-startup-gate","label":"Tasks Storage Startup Gate","domain":"Tasks","source":"services/projects/TaskProductionStartupGate.qml","kind":"Shared owner projection","owner":"services/hub/ApolloHubTodoStore.qml / startupGate","detail":"Existing one-shot storage route selection, not provider availability or write authority.","relationships":[{"label":"Shell scalar observation","source":"shell.qml","marker":"taskStartupRoute: ApolloHubTodoStore.startupRouteR3p7"}]},
    {"id":"social-identity-store","label":"Social Identity Store","domain":"Social","source":"services/social/SocialIdentityStore.qml","kind":"Shared singleton","owner":"CameraW existing SocialIdentityStore consumer","detail":"Local identity storage state only; not identity contents, authentication or credentials.","relationships":[{"label":"Shell scalar observation","source":"shell.qml","marker":"socialIdentityStorage: cameraWindow.tomographSocialIdentityStorage"}]},
    {"id":"social-account-details-store","label":"Social Account Metadata Store","domain":"Social","source":"services/social/SocialAccountDetailsStore.qml","kind":"Shared singleton","owner":"CameraW existing SocialAccountDetailsStore consumer","detail":"Local account alias metadata storage lifecycle only; no account names, credentials or sign-in status.","relationships":[{"label":"Shell scalar observation","source":"shell.qml","marker":"socialAccountStorage: cameraWindow.tomographSocialAccountStorage"}]},
    {"id":"finance-budget","label":"Budget Reader","domain":"Finance","source":"services/finance/FinanceBudgetReadService.qml","kind":"Lazy owner projection","owner":"widgets/FinanceW.qml / financeBudget","detail":"Existing Finance reader lifecycle only; no records, requests, amounts, credentials, or activation.","relationships":[{"label":"Shell scalar observation","source":"shell.qml","marker":"financeBudgetState: financeWidgetHost.window ? financeWidgetHost.window.tomographFinanceBudgetState : \"NOT_MOUNTED\""}]},
    {"id":"finance-market","label":"Public Market Reader","domain":"Finance","source":"services/finance/FinanceMarketReadService.qml","kind":"Lazy owner projection","owner":"widgets/FinanceW.qml / marketService","detail":"Existing Finance reader lifecycle only; no records, requests, amounts, credentials, or activation.","relationships":[{"label":"Shell scalar observation","source":"shell.qml","marker":"financeMarketState: financeWidgetHost.window ? financeWidgetHost.window.tomographFinanceMarketState : \"NOT_MOUNTED\""}]},
    {"id":"finance-crawl","label":"Saved Crawl Reader","domain":"Finance","source":"services/finance/FinanceCrawlReadService.qml","kind":"Lazy owner projection","owner":"widgets/FinanceW.qml / crawlService","detail":"Existing Finance reader lifecycle only; no records, requests, amounts, credentials, or activation.","relationships":[{"label":"Shell scalar observation","source":"shell.qml","marker":"financeCrawlState: financeWidgetHost.window ? financeWidgetHost.window.tomographFinanceCrawlState : \"NOT_MOUNTED\""}]},
    {"id":"finance-sec","label":"SEC Reader","domain":"Finance","source":"services/finance/FinanceSecReadService.qml","kind":"Lazy owner projection","owner":"widgets/FinanceW.qml / secService","detail":"Existing Finance reader lifecycle only; no records, requests, amounts, credentials, or activation.","relationships":[{"label":"Shell scalar observation","source":"shell.qml","marker":"financeSecState: financeWidgetHost.window ? financeWidgetHost.window.tomographFinanceSecState : \"NOT_MOUNTED\""}]},
    {"id":"finance-sec-document","label":"SEC Document Reader","domain":"Finance","source":"services/finance/FinanceSecDocumentReadService.qml","kind":"Lazy owner projection","owner":"widgets/FinanceW.qml / secDocumentService","detail":"Existing Finance reader lifecycle only; no records, requests, amounts, credentials, or activation.","relationships":[{"label":"Shell scalar observation","source":"shell.qml","marker":"financeSecDocumentState: financeWidgetHost.window ? financeWidgetHost.window.tomographFinanceSecDocumentState : \"NOT_MOUNTED\""}]},
    {"id":"finance-sec-price","label":"SEC Price Reader","domain":"Finance","source":"services/finance/FinanceSecPriceReadService.qml","kind":"Lazy owner projection","owner":"widgets/FinanceW.qml / secPriceService","detail":"Existing Finance reader lifecycle only; no records, requests, amounts, credentials, or activation.","relationships":[{"label":"Shell scalar observation","source":"shell.qml","marker":"financeSecPriceState: financeWidgetHost.window ? financeWidgetHost.window.tomographFinanceSecPriceState : \"NOT_MOUNTED\""}]},
    {"id":"telemetry-health-producer","label":"APOLLO CONSOLE Telemetry Health","domain":"Notifications","source":"services/notifications/CpuPlusTelemetryHealthNotificationProducer.qml","kind":"Passive owner projection","owner":"telemetryHealthNotice","detail":"Existing completed-sample health policy; not a new sample or current hardware health.","relationships":[{"label":"Shell scalar observation","source":"shell.qml","marker":"telemetryNoticeHealth: telemetryHealthNotice.state.health"}]},
    {"id":"app-support-health-producer","label":"App Support Health","domain":"Notifications","source":"services/notifications/AppSupportHealthNotificationProducer.qml","kind":"Event-driven read-only evidence","owner":"appSupportNotice","detail":"GTK user service timeout and concurrent Desktop portal request evidence with verified supported requesting-app labels; no application-health verdict or attribution to a specific backend request. Recovery authority remains with protected Kill.","relationships":[{"label":"Shell scalar observation","source":"shell.qml","marker":"appSupportHealth: appSupportNotice.health"}]},
    {"id":"notification-persistence-health","label":"Notification Storage Health","domain":"Notifications","source":"services/notifications/NotificationsPersistenceHealthProducer.qml","kind":"Passive owner projection","owner":"notificationsHealthNotice","detail":"Last observed storage outcome per history, policy and favorites; not a new load or save.","relationships":[{"label":"Shell scalar observation","source":"shell.qml","marker":"notificationHistoryHealth: notificationsHealthNotice.state.history || \"unknown\""},{"label":"Shell scalar observation","source":"shell.qml","marker":"notificationPolicyHealth: notificationsHealthNotice.state.policy || \"unknown\""},{"label":"Shell scalar observation","source":"shell.qml","marker":"notificationFavoritesHealth: notificationsHealthNotice.state.favorites || \"unknown\""}]},
    {"id":"resource-pressure-producer","label":"Resource Pressure Alerts","domain":"Notifications","source":"services/notifications/ResourcePressureNotificationProducer.qml","kind":"Passive owner projection","owner":"resourcePressureNotice","detail":"Existing sustained notification policy state; not utilization, capacity or live pressure measurement.","relationships":[{"label":"Shell scalar observation","source":"shell.qml","marker":"resourceMemoryAlert: resourcePressureNotice.memoryAlertLevel"},{"label":"Shell scalar observation","source":"shell.qml","marker":"resourceStorageAlert: resourcePressureNotice.storageAlertLevel"}]},
    {"id":"hifi-cue-route","label":"Hi-Fi Cue Monitor Route","domain":"Media","source":"widgets/MediaDeckCueRoute.qml","kind":"Passive owner projection","owner":"MediaDeckW / cueMonitorRoute","detail":"Existing CUE lease phase only; no output device or track content, no lease action.","relationships":[{"label":"Shell scalar observation","source":"shell.qml","marker":"hifiCuePhase: sharedMediaDock.systemMonitorDeck.tomographCuePhase"}]},
    {"id":"hifi-layout-store","label":"Hi-Fi Docked Layout Store","domain":"Media","source":"widgets/MediaDeckDockedLayoutStore.qml","kind":"Passive owner projection","owner":"MediaDeckW / dockedLayout","detail":"Existing presentation storage lifecycle only, without geometry or display identifiers.","relationships":[{"label":"Shell scalar observation","source":"shell.qml","marker":"hifiLayoutStorage: sharedMediaDock.systemMonitorDeck.tomographLayoutStorage"}]},
    {"id":"hifi-desktop-media-bridge","label":"Hi-Fi Desktop Media Bridge","domain":"Media","source":"widgets/MediaDeckDesktopMediaBridge.qml","kind":"Passive owner projection","owner":"MediaDeckW / desktopMediaStore","detail":"Existing explicit bridge request busy flag only; no file paths, contents, receipts or placement.","relationships":[{"label":"Shell scalar observation","source":"shell.qml","marker":"hifiDesktopMediaBusy: sharedMediaDock.systemMonitorDeck.tomographDesktopMediaBusy"}]},
    {"id":"forest-preferences","label":"Forest Preference Store","domain":"Forest","source":"services/forest/ForestPreferenceStore.qml","kind":"Shared owner projection","owner":"widgets/ForestW.qml / preferenceStore","detail":"Existing local preference owner lifecycle only; no preferences, model identities, or runtime authority.","relationships":[{"label":"Shell scalar observation","source":"shell.qml","marker":"forestPreferencesStatus: forestWindow.tomographForestPreferencesStatus"},{"label":"Resident Forest owner","source":"widgets/ForestW.qml","marker":"id: preferenceStore"}]},
    {"id":"forest-inventory","label":"Forest Model Inventory","domain":"Forest","source":"services/forest/ForestInventoryAdapter.qml","kind":"Shared owner projection","owner":"widgets/ForestW.qml / localInventory","detail":"Existing explicit inventory observation status; not inference readiness or a fresh scan.","relationships":[{"label":"Shell scalar observation","source":"shell.qml","marker":"forestInventoryStatus: forestWindow.tomographForestInventoryStatus"},{"label":"Resident Forest owner","source":"widgets/ForestW.qml","marker":"id: localInventory"}]},
    {"id":"forest-capacity-diagnostic","label":"Forest Capacity Diagnostic","domain":"Forest","source":"services/forest/ForestCapacityAdapter.qml","kind":"Manual owner projection","owner":"Forest Diagnostics / existing capacity adapter","detail":"Last explicit P2C CHECK status and sanitized host memory/CPU hints only; stale or unavailable values are cleared. No model identity, device identity, live utilization, calibrated requirements or admission. Overview only; no new history or resource collection.","relationships":[{"label":"Existing diagnostic owner","source":"widgets/ForestHardwareCapacityView.qml","marker":"id: capacity"},{"label":"Forest owner projection","source":"widgets/ForestW.qml","marker":"readonly property var passiveCapacityReport: fixtureOnly ? null : forestDiagnosticsPopup.passiveCapacityReport"},{"label":"Shell shared consumer","source":"shell.qml","marker":"forestCapacityReport: forestWindow.passiveCapacityReport"}]},
    {"id":"forest-residency","label":"Forest Model Residency","domain":"Forest","source":"services/forest/ForestResidencyAdapter.qml","kind":"Shared owner projection","owner":"widgets/ForestW.qml / modelResidency","detail":"Existing residency observation status, including expiry; not model identities, resource use, or permission.","relationships":[{"label":"Shell scalar observation","source":"shell.qml","marker":"forestResidencyStatus: forestWindow.tomographForestResidencyStatus"},{"label":"Resident Forest owner","source":"widgets/ForestW.qml","marker":"id: modelResidency"}]},
    {"id":"hospital-doctor-runtime","label":"Hospital Doctor Runtime","domain":"Hospital","source":"services/hospital/HospitalDoctorRuntimeService.qml","kind":"Widget-owned workflow projection","owner":"widgets/HospitalW.qml / doctorRuntimeService","detail":"Selected Hospital runtime owner flags only; not a roster, clinical records, process IDs or proof of live authority.","relationships":[{"label":"Existing widget owner","source":"widgets/HospitalW.qml","marker":"id: doctorRuntimeService"},{"label":"Shell scalar observation","source":"shell.qml","marker":"hospitalRuntimeOperating: hospitalWindow.tomographHospitalRuntimeOperating"},{"label":"Shell scalar observation","source":"shell.qml","marker":"hospitalRuntimeRefreshing: hospitalWindow.tomographHospitalRuntimeRefreshing"},{"label":"Shell scalar observation","source":"shell.qml","marker":"hospitalRuntimeCancelling: hospitalWindow.tomographHospitalRuntimeCancelling"},{"label":"Shell scalar observation","source":"shell.qml","marker":"hospitalRuntimeQuickRunning: hospitalWindow.tomographHospitalRuntimeQuickRunning"},{"label":"Shell scalar observation","source":"shell.qml","marker":"hospitalRuntimeFeedbackRunning: hospitalWindow.tomographHospitalRuntimeFeedbackRunning"}]},
    {"id":"hospital-persistent-dispatch","label":"Hospital Persistent Dispatch","domain":"Hospital","source":"services/hospital/HospitalPersistentDispatchService.qml","kind":"Widget-owned workflow projection","owner":"widgets/HospitalW.qml / persistentDispatchService","detail":"Existing dispatch busy flag only; no room, session, message, specialist, result or command.","relationships":[{"label":"Existing widget owner","source":"widgets/HospitalW.qml","marker":"id: persistentDispatchService"},{"label":"Shell scalar observation","source":"shell.qml","marker":"hospitalDispatchBusy: hospitalWindow.tomographHospitalDispatchBusy"}]},
    {"id":"hospital-room-report-reader","label":"Hospital Room Report Reader","domain":"Hospital","source":"services/hospital/HospitalRoomReportService.qml","kind":"Widget-owned workflow projection","owner":"widgets/HospitalW.qml / roomReportService","detail":"Existing room report-list loading flag only; no reports, counts, identities or new read.","relationships":[{"label":"Existing widget owner","source":"widgets/HospitalW.qml","marker":"id: roomReportService"},{"label":"Shell scalar observation","source":"shell.qml","marker":"hospitalReportLoading: hospitalWindow.tomographHospitalReportLoading"}]},
    {"id":"hospital-report-catalog","label":"Hospital Report Catalog","domain":"Hospital","source":"services/hospital/HospitalRoomReportCatalogService.qml","kind":"Widget-owned workflow projection","owner":"widgets/HospitalW.qml / roomReportCatalogService","detail":"Existing report catalog loading flag only; no catalog rows or receipt content.","relationships":[{"label":"Existing widget owner","source":"widgets/HospitalW.qml","marker":"id: roomReportCatalogService"},{"label":"Shell scalar observation","source":"shell.qml","marker":"hospitalReportCatalogLoading: hospitalWindow.tomographHospitalReportCatalogLoading"}]},
    {"id":"hospital-assignment-service","label":"Hospital Assignment Service","domain":"Hospital","source":"services/hospital/HospitalAssignmentService.qml","kind":"Widget-owned workflow projection","owner":"widgets/HospitalW.qml / assignmentService","detail":"Existing assignment read/write/orchestration flags only; no assignment content, operation names, permissions or dispatch.","relationships":[{"label":"Existing widget owner","source":"widgets/HospitalW.qml","marker":"id: assignmentService"},{"label":"Shell scalar observation","source":"shell.qml","marker":"hospitalAssignmentLoading: hospitalWindow.tomographHospitalAssignmentLoading"},{"label":"Shell scalar observation","source":"shell.qml","marker":"hospitalAssignmentWriting: hospitalWindow.tomographHospitalAssignmentWriting"},{"label":"Shell scalar observation","source":"shell.qml","marker":"hospitalAssignmentOrchestrating: hospitalWindow.tomographHospitalAssignmentOrchestrating"}]},
    {"id":"time-machine-save-bridge","label":"Time Machine Save Bridge","domain":"Time Machine","source":"services/time/MachineSaveBridgeV2.py","kind":"Widget-owned workflow projection","owner":"widgets/TimeW.qml / machineSaveBridgeProcess","detail":"Existing Save Bridge workflow busy flag only; no save actions, checkpoint content, geometry or keys.","relationships":[{"label":"Existing widget owner","source":"widgets/TimeW.qml","marker":"id: machineSaveBridgeProcess"},{"label":"Shell scalar observation","source":"shell.qml","marker":"timeMachineSaveBusy: timewWindow.machineSaveBridgeBusy"}]},
    {"id":"time-machine-capture","label":"Time Machine Capture","domain":"Time Machine","source":"services/time/MachineSwayRead.py","kind":"Widget-owned workflow projection","owner":"widgets/TimeW.qml / machineCaptureProcess","detail":"Existing capture workflow busy flag only; no windows, display topology, paths or capture action.","relationships":[{"label":"Existing widget owner","source":"widgets/TimeW.qml","marker":"id: machineCaptureProcess"},{"label":"Shell scalar observation","source":"shell.qml","marker":"timeMachineCaptureBusy: timewWindow.machineCaptureBusy"}]},
    {"id":"time-machine-store","label":"Time Machine Store","domain":"Time Machine","source":"widgets/TimeW.qml","kind":"Widget-owned workflow projection","owner":"widgets/TimeW.qml / machineStoreProcess","detail":"Existing checkpoint-store operation busy flag only; no stored records or operation details.","relationships":[{"label":"Existing widget owner","source":"widgets/TimeW.qml","marker":"id: machineStoreProcess"},{"label":"Shell scalar observation","source":"shell.qml","marker":"timeMachineStoreBusy: timewWindow.machineStoreBusy"}]},
    {"id":"time-machine-review","label":"Time Machine Review","domain":"Time Machine","source":"widgets/TimeW.qml","kind":"Widget-owned workflow projection","owner":"widgets/TimeW.qml / machineResolverProcess","detail":"Distinct existing resolver, move review, local preview, V2 review and confirmation operation flags; not authority, applied geometry or checkpoint content.","relationships":[{"label":"Existing widget owner","source":"widgets/TimeW.qml","marker":"id: machineResolverProcess"},{"label":"Existing review stage","source":"widgets/TimeW.qml","marker":"id: machineMoveReviewProcess"},{"label":"Existing review stage","source":"widgets/TimeW.qml","marker":"id: machineM5PreviewProcess"},{"label":"Existing review stage","source":"widgets/TimeW.qml","marker":"id: machineV2ReviewProcess"},{"label":"Existing review stage","source":"widgets/TimeW.qml","marker":"id: machineConfirmPreviewProcess"},{"label":"Shell scalar observation","source":"shell.qml","marker":"timeMachineResolverBusy: timewWindow.machineResolverBusy"},{"label":"Shell scalar observation","source":"shell.qml","marker":"timeMachineMoveReviewBusy: timewWindow.machineMoveReviewBusy"},{"label":"Shell scalar observation","source":"shell.qml","marker":"timeMachineLocalPreviewBusy: timewWindow.machineM5PreviewBusy"},{"label":"Shell scalar observation","source":"shell.qml","marker":"timeMachineV2ReviewBusy: timewWindow.machineV2ReviewBusy"},{"label":"Shell scalar observation","source":"shell.qml","marker":"timeMachineConfirmationBusy: timewWindow.machineConfirmationBusy"}]},
    {"id":"time-machine-restore","label":"Time Machine Restore","domain":"Time Machine","source":"widgets/TimeW.qml","kind":"Widget-owned workflow projection","owner":"widgets/TimeW.qml / machineAutoRestoreProcess","detail":"Existing single-apply and automatic restore operation flags, not success, launch permission or desktop state.","relationships":[{"label":"Existing widget owner","source":"widgets/TimeW.qml","marker":"id: machineAutoRestoreProcess"},{"label":"Existing single-apply stage","source":"widgets/TimeW.qml","marker":"id: machineApplyOneProcess"},{"label":"Shell scalar observation","source":"shell.qml","marker":"timeMachineApplyBusy: timewWindow.machineApplyBusy"},{"label":"Shell scalar observation","source":"shell.qml","marker":"timeMachineAutoRestoreBusy: timewWindow.machineAutoRestoreBusy"}]},
    {"id":"network-link-policy","label":"Network Link Policy","domain":"Connections","source":"services/notifications/NetworkLinkNotificationProducer.qml","kind":"Existing owner projection","owner":"modules/Network.qml / networkLinkProducer","detail":"Last local Wi-Fi/Ethernet link policy observations; no network names, addresses, signal metrics, or new polling.","relationships":[{"label":"Shell scalar observation","source":"shell.qml","marker":"networkWifiLink: sharedNetworkDock.tomographWifiLink"},{"label":"Shell scalar observation","source":"shell.qml","marker":"networkEthernetLink: sharedNetworkDock.tomographEthernetLink"}]},
    {"id":"network-internet-policy","label":"Network Internet Policy","domain":"Connections","source":"services/notifications/NetworkInternetHealthNotificationProducer.qml","kind":"Existing owner projection","owner":"modules/Network.qml / networkInternetHealthProducer","detail":"Existing bounded external-probe policy observation only; not whole-Internet health, a gateway measurement or a new probe.","relationships":[{"label":"Shell scalar observation","source":"shell.qml","marker":"networkInternetPolicy: sharedNetworkDock.tomographInternetPolicy"}]},
    {"id":"audio-output-policy","label":"Audio Default Output Policy","domain":"Audio","source":"services/notifications/AudioOutputHealthNotificationProducer.qml","kind":"Existing owner projection","owner":"modules/Volumebar.qml / outputHealthNotice","detail":"Last default-output readiness policy observation; no sink name, volume, control or new sample.","relationships":[{"label":"Shell scalar observation","source":"shell.qml","marker":"audioOutputPolicy: sharedVolumeDock.tomographOutputPolicy"}]},
    {"id":"hardware-nameplate-cache","label":"Hardware Nameplate Cache","domain":"System","source":"services/system/SystemHardwareNameplates.qml","kind":"Existing owner projection","owner":"shell.qml / sharedHardwareNameplates","detail":"Existing presentation-cache worker busy flag only; no model, hardware handle, fingerprint or resource measurement.","relationships":[{"label":"Shell scalar observation","source":"shell.qml","marker":"hardwareNameplateBusy: sharedHardwareNameplates.busy"}]},
    {"id":"apollo-song-layout","label":"Apollo Song Cord Layout","domain":"Connections","source":"widgets/ApolloSongCordLayouts.qml","kind":"Existing owner projection","owner":"shell.qml / apolloSongLayouts","detail":"Existing cord layout worker/roster loading flag only; no cord positions, assignments or mutations.","relationships":[{"label":"Shell scalar observation","source":"shell.qml","marker":"apolloCordLayoutLoading: apolloSongLayouts.loading"}]},
    {"id":"hifi-managed-library","label":"Hi-Fi Managed Library","domain":"Media","source":"services/media/PersistentHifiPlayer.qml","kind":"Existing owner projection","owner":"widgets/MediaDeckW.qml / managedLibrary","detail":"Role-specific managed library owner state; stopped observation is distinct from ready/idle. No peer, media path, track or start action.","relationships":[{"label":"Shell scalar observation","source":"shell.qml","marker":"hifiLibraryPhase: sharedMediaDock.systemMonitorDeck.tomographLibraryPhase"}]},
    {"id":"hifi-managed-radio","label":"Hi-Fi Managed Radio","domain":"Media","source":"services/media/PersistentHifiPlayer.qml","kind":"Existing owner projection","owner":"widgets/MediaDeckW.qml / managedRadio","detail":"Role-specific managed radio owner state; no peer, station, audio route or restart action.","relationships":[{"label":"Shell scalar observation","source":"shell.qml","marker":"hifiRadioPhase: sharedMediaDock.systemMonitorDeck.tomographRadioPhase"}]},
    {"id":"hifi-managed-optical","label":"Hi-Fi Managed Optical","domain":"Media","source":"services/media/PersistentHifiPlayer.qml","kind":"Existing owner projection","owner":"widgets/MediaDeckW.qml / managedOptical","detail":"Role-specific managed optical owner state; no disc, file, peer or start action.","relationships":[{"label":"Shell scalar observation","source":"shell.qml","marker":"hifiOpticalPhase: sharedMediaDock.systemMonitorDeck.tomographOpticalPhase"}]},
    {"id":"hifi-headless-media-controllers","label":"Hi-Fi Headless Media Controllers","domain":"Media","source":"services/media/HeadlessMediaController.qml","kind":"Existing owner projection","owner":"widgets/MediaDeckW.qml / ownedMpd, splitRadioMpd, opticalMpd, sharedMpd","detail":"Four distinct existing non-snapshot command busy flags; no playback payload, route identifiers, queue, media path or request.","relationships":[{"label":"Shell scalar observation","source":"shell.qml","marker":"hifiOwnedMpdBusy: sharedMediaDock.systemMonitorDeck.tomographOwnedMpdBusy"},{"label":"Shell scalar observation","source":"shell.qml","marker":"hifiRadioMpdBusy: sharedMediaDock.systemMonitorDeck.tomographRadioMpdBusy"},{"label":"Shell scalar observation","source":"shell.qml","marker":"hifiOpticalMpdBusy: sharedMediaDock.systemMonitorDeck.tomographOpticalMpdBusy"},{"label":"Shell scalar observation","source":"shell.qml","marker":"hifiSharedMpdBusy: sharedMediaDock.systemMonitorDeck.tomographSharedMpdBusy"}]},
    {"id":"appcontrol-file-owner","label":"App Control File Browser","domain":"App Control","source":"services/files/FileService.qml","kind":"Existing owner projection","owner":"widgets/AppControlW.qml / fileService","detail":"Existing cold App Control file service scan/search flags only; no directories, queries, contents, activation or access grant.","relationships":[{"label":"Shell scalar observation","source":"shell.qml","marker":"appFileScan: appControlHost.window ? (appControlHost.window.fileScanLoading ? \"BUSY\" : \"CLEAR\") : \"NOT_MOUNTED\""},{"label":"Shell scalar observation","source":"shell.qml","marker":"appFileSearch: appControlHost.window ? (appControlHost.window.fileSearchLoading ? \"BUSY\" : \"CLEAR\") : \"NOT_MOUNTED\""}]},
    {"id":"appcontrol-remote-owner","label":"App Control Remote Inventory","domain":"App Control","source":"services/remote/RemoteController.qml","kind":"Existing owner projection","owner":"widgets/AppControlW.qml / remoteController","detail":"Existing cold remote inventory scan flag only; no hosts, account names, SSH parameters or connection action.","relationships":[{"label":"Shell scalar observation","source":"shell.qml","marker":"appRemoteScan: appControlHost.window ? (appControlHost.window.remoteScanLoading ? \"BUSY\" : \"CLEAR\") : \"NOT_MOUNTED\""}]},
    {"id":"shelf-media-browser","label":"Credenza Media Browser","domain":"Credenza","source":"services/files/FileService.qml","kind":"Existing owner projection","owner":"widgets/CredenzaW.qml / shelfFiles","detail":"Existing descriptor-pinned media browse scan flag, distinct from ordinary files; no paths or records.","relationships":[{"label":"Shell scalar observation","source":"shell.qml","marker":"shelfMediaBrowseBusy: shelfWindow.tomographMediaBrowseBusy"}]},
    {"id":"shelf-ordinary-browser","label":"Credenza Ordinary File Browser","domain":"Credenza","source":"services/files/FileService.qml","kind":"Existing owner projection","owner":"widgets/CredenzaW.qml / ordinaryFiles","detail":"Existing ordinary-file browse scan flag, distinct from media; no directory identity, paths or entries.","relationships":[{"label":"Shell scalar observation","source":"shell.qml","marker":"shelfFileBrowseBusy: shelfWindow.tomographFileBrowseBusy"}]},
    {"id":"shelf-file-edit","label":"Credenza File Edit Worker","domain":"Credenza","source":"scripts/credenza_file_mutation.py","kind":"Existing owner projection","owner":"widgets/CredenzaW.qml / fileEditProcess","detail":"Existing explicit edit worker running flag; no edit request, receipt, file path, filename or write authority.","relationships":[{"label":"Shell scalar observation","source":"shell.qml","marker":"shelfFileEditRunning: shelfWindow.tomographFileEditRunning"}]},
    {"id":"camera-workflow","label":"Camera Capture and Gallery","domain":"Camera","source":"scripts/camera/camera_cli.py","kind":"Existing owner projection","owner":"widgets/CameraW.qml / cameraProcess, zoomWebProcess","detail":"Existing Camera command and Zoom web helper busy flags only. No recording status assertion, media data, paths, capture or browser control.","relationships":[{"label":"Shell scalar observation","source":"shell.qml","marker":"cameraCommandBusy: cameraWindow.busy"},{"label":"Shell scalar observation","source":"shell.qml","marker":"cameraZoomWebBusy: cameraWindow.zoomWebBusy"}]},
    {"id":"trash-gio-owner","label":"Trash GIO Owner","domain":"Trash","source":"modules/Trash.qml","kind":"Existing owner projection","owner":"modules/Trash.qml / trashProcess","detail":"Existing GIO Trash request busy flag only; no paths, revision, entries, recovery receipt, restore or destructive operation.","relationships":[{"label":"Shell scalar observation","source":"shell.qml","marker":"trashGioBusy: trashWindow.busy"}]},
    {"id":"trash-archive-workflows","label":"Trash Archive Workflows","domain":"Trash","source":"modules/Trash.qml","kind":"Existing owner projection","owner":"modules/Trash.qml / archiveProcess, archiveV2Process, archiveChainProcess, snapshotCaptureProcess","detail":"Existing independent index, copy index, chain audit and snapshot request flags only. No record bodies, copy identifiers, audit result, or snapshot authority.","relationships":[{"label":"Shell scalar observation","source":"shell.qml","marker":"trashArchiveBusy: trashWindow.archiveBusy"},{"label":"Shell scalar observation","source":"shell.qml","marker":"trashArchiveV2Busy: trashWindow.archiveV2Busy"},{"label":"Shell scalar observation","source":"shell.qml","marker":"trashArchiveChainBusy: trashWindow.archiveChainBusy"},{"label":"Shell scalar observation","source":"shell.qml","marker":"trashSnapshotBusy: trashWindow.snapshotBusy"}]},
    {"id":"trash-research-owner","label":"Trash Managed Research","domain":"Trash","source":"modules/Trash.qml","kind":"Existing owner projection","owner":"modules/Trash.qml / researchProcess","detail":"Existing managed research-copy request busy flag only. No content, IDs, burn scope, deletion or revision access.","relationships":[{"label":"Shell scalar observation","source":"shell.qml","marker":"trashResearchBusy: trashWindow.researchBusy"}]},
    {"id":"company-vector-sidecar","label":"Company Vector Sidecar","domain":"Company","source":"services/company/CompanyVectorSidecarController.qml","kind":"Existing owner projection","owner":"widgets/CompanyCoveragePane.qml / vectorController","detail":"Existing loaded Company Coverage sidecar status, not native embedding or child authority; optional Coverage unmounted distinct.","relationships":[{"label":"Shell scalar observation","source":"shell.qml","marker":"companyVectorSidecarStatus: companyNetworkWindow.tomographVectorSidecarStatus"}]},
    {"id":"company-hub-store","label":"Company Hub Store","domain":"Company","source":"services/company/CompanyHubStore.qml","kind":"Existing owner projection","owner":"widgets/CompanyCoveragePane.qml / hubStore","detail":"Existing optional Coverage hub storage lifecycle; no locations, hub records, identities, permissions or new load.","relationships":[{"label":"Shell scalar observation","source":"shell.qml","marker":"companyHubStorage: companyNetworkWindow.tomographHubStorage"}]},
    {"id":"company-vector-bridge","label":"Company Optional Vector Bridge","domain":"Company","source":"widgets/CompanyVectorBridgeLink.qml","kind":"Existing owner projection","owner":"widgets/CompanyNetworkW.qml / vectorBridgeLink","detail":"Existing optional bridge enabled/wire-bound projection; no geometry, native child PID, launch intent, input admission or pixel verification.","relationships":[{"label":"Shell scalar observation","source":"shell.qml","marker":"companyVectorBridgeState: companyNetworkWindow.tomographVectorBridgeState"}]},
    {"id":"social-external-header","label":"Social External Header Owner","domain":"Social","source":"widgets/messanger/SocialExternalHeaderOwner.qml","kind":"Existing owner projection","owner":"widgets/messanger/MessagingW.qml / headerOwner","detail":"Existing header transition phase, including HOLD; no external window identifiers, identity, geometry or operation.","relationships":[{"label":"Shell scalar observation","source":"shell.qml","marker":"socialExternalHeaderPhase: messagingWindow.tomographExternalHeaderPhase"}]},
    {"id":"social-browser-inspection","label":"Social Browser Inspection","domain":"Social","source":"widgets/messanger/MessagingW.qml","kind":"Existing owner projection","owner":"widgets/messanger/MessagingW.qml / browserWindowInspectProcess","detail":"Existing read-only browser-inspection busy flag; no authentication state, account, browser identity, host window or new inspection.","relationships":[{"label":"Shell scalar observation","source":"shell.qml","marker":"socialBrowserInspectionBusy: messagingWindow.browserWindowInspectionBusy"}]},
    {"id":"git-control-reader","label":"Git Control Owner","domain":"Git","source":"services/git/GitService.qml","kind":"Cold owner projection","owner":"widgets/GitW.qml / gitService","detail":"Existing cold Git repository discovery, settled refresh and action flags; no repository path, command, credentials or new request.","relationships":[{"label":"Existing GitW owner","source":"widgets/GitW.qml","marker":"id: gitService"},{"label":"Shell scalar observation","source":"shell.qml","marker":"gitDiscovery: gitHost.window ? (gitHost.window.tomographGitDiscovery ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\""},{"label":"Shell scalar observation","source":"shell.qml","marker":"gitRefreshRead: gitHost.window ? (gitHost.window.tomographGitRefreshRead ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\""},{"label":"Shell scalar observation","source":"shell.qml","marker":"gitControlAction: gitHost.window ? (gitHost.window.tomographGitControlAction ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\""}]},
    {"id":"git-repository-owner","label":"Git Repository Owner","domain":"Git","source":"services/git/GitRepositoryService.qml","kind":"Cold owner projection","owner":"widgets/GitW.qml / repositoryService","detail":"Existing repository view refresh and action flags only; no remotes, paths, action names or permission.","relationships":[{"label":"Existing GitW owner","source":"widgets/GitW.qml","marker":"id: repositoryService"},{"label":"Shell scalar observation","source":"shell.qml","marker":"gitRepositoryRefresh: gitHost.window ? (gitHost.window.tomographGitRepositoryRefresh ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\""},{"label":"Shell scalar observation","source":"shell.qml","marker":"gitRepositoryAction: gitHost.window ? (gitHost.window.tomographGitRepositoryAction ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\""}]},
    {"id":"git-history-owner","label":"Git History Owner","domain":"Git","source":"services/git/GitHistoryService.qml","kind":"Cold owner projection","owner":"widgets/GitW.qml / historyService","detail":"Existing history, detail, diff, query, reflog and action flags only; no revision, commit, diff, query, or write content.","relationships":[{"label":"Existing GitW owner","source":"widgets/GitW.qml","marker":"id: historyService"},{"label":"Shell scalar observation","source":"shell.qml","marker":"gitHistoryRefresh: gitHost.window ? (gitHost.window.tomographGitHistoryRefresh ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\""},{"label":"Shell scalar observation","source":"shell.qml","marker":"gitHistoryDetail: gitHost.window ? (gitHost.window.tomographGitHistoryDetail ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\""},{"label":"Shell scalar observation","source":"shell.qml","marker":"gitHistoryDiff: gitHost.window ? (gitHost.window.tomographGitHistoryDiff ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\""},{"label":"Shell scalar observation","source":"shell.qml","marker":"gitHistoryQuery: gitHost.window ? (gitHost.window.tomographGitHistoryQuery ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\""},{"label":"Shell scalar observation","source":"shell.qml","marker":"gitHistoryReflog: gitHost.window ? (gitHost.window.tomographGitHistoryReflog ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\""},{"label":"Shell scalar observation","source":"shell.qml","marker":"gitHistoryAction: gitHost.window ? (gitHost.window.tomographGitHistoryAction ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\""}]},
    {"id":"git-blame-owner","label":"Git Blame Owner","domain":"Git","source":"services/git/GitBlameService.qml","kind":"Cold owner projection","owner":"widgets/GitW.qml / blameService","detail":"Existing blame read busy flag; no author, file, line or commit data.","relationships":[{"label":"Existing GitW owner","source":"widgets/GitW.qml","marker":"id: blameService"},{"label":"Shell scalar observation","source":"shell.qml","marker":"gitBlameBusy: gitHost.window ? (gitHost.window.tomographGitBlameBusy ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\""}]},
    {"id":"git-changes-owner","label":"Git Changes Owner","domain":"Git","source":"services/git/GitChangesService.qml","kind":"Cold owner projection","owner":"widgets/GitW.qml / changesService","detail":"Existing changes refresh, preview, hunk and action flags only; no diff, file, stage or write action.","relationships":[{"label":"Existing GitW owner","source":"widgets/GitW.qml","marker":"id: changesService"},{"label":"Shell scalar observation","source":"shell.qml","marker":"gitChangesRefresh: gitHost.window ? (gitHost.window.tomographGitChangesRefresh ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\""},{"label":"Shell scalar observation","source":"shell.qml","marker":"gitChangesPreview: gitHost.window ? (gitHost.window.tomographGitChangesPreview ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\""},{"label":"Shell scalar observation","source":"shell.qml","marker":"gitChangesHunk: gitHost.window ? (gitHost.window.tomographGitChangesHunk ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\""},{"label":"Shell scalar observation","source":"shell.qml","marker":"gitChangesAction: gitHost.window ? (gitHost.window.tomographGitChangesAction ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\""}]},
    {"id":"git-branch-workspace","label":"Git Branch Workspace","domain":"Git","source":"services/git/GitBranchWorkspaceService.qml","kind":"Cold owner projection","owner":"widgets/GitW.qml / branchWorkspaceService","detail":"Existing branch-workspace refresh/action flags only; no branch name, repository path or operation authority.","relationships":[{"label":"Existing GitW owner","source":"widgets/GitW.qml","marker":"id: branchWorkspaceService"},{"label":"Shell scalar observation","source":"shell.qml","marker":"gitBranchRefresh: gitHost.window ? (gitHost.window.tomographGitBranchRefresh ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\""},{"label":"Shell scalar observation","source":"shell.qml","marker":"gitBranchAction: gitHost.window ? (gitHost.window.tomographGitBranchAction ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\""}]},
    {"id":"git-repository-snapshot","label":"Git Repository Snapshot","domain":"Git","source":"services/git/GitRepositorySnapshotService.qml","kind":"Cold owner projection","owner":"widgets/GitW.qml / repositorySnapshotService","detail":"Existing repository snapshot busy flag only; no checkpoint, repository or snapshot content.","relationships":[{"label":"Existing GitW owner","source":"widgets/GitW.qml","marker":"id: repositorySnapshotService"},{"label":"Shell scalar observation","source":"shell.qml","marker":"gitSnapshotBusy: gitHost.window ? (gitHost.window.tomographGitSnapshotBusy ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\""}]},
    {"id":"git-operation-recovery","label":"Git Operation Recovery","domain":"Git","source":"services/git/GitOperationRecoveryService.qml","kind":"Cold owner projection","owner":"widgets/GitW.qml / operationRecoveryService","detail":"Existing recovery owner busy flag only; no journal record, recovery target or restore action.","relationships":[{"label":"Existing GitW owner","source":"widgets/GitW.qml","marker":"id: operationRecoveryService"},{"label":"Shell scalar observation","source":"shell.qml","marker":"gitRecoveryBusy: gitHost.window ? (gitHost.window.tomographGitRecoveryBusy ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\""}]},
    {"id":"git-conflict-editor","label":"Git Conflict Editor","domain":"Git","source":"services/git/GitConflictEditorService.qml","kind":"Cold owner projection","owner":"widgets/GitW.qml / conflictEditorService","detail":"Existing conflict editor loading and operation flags only; no conflict payload or file content.","relationships":[{"label":"Existing GitW owner","source":"widgets/GitW.qml","marker":"id: conflictEditorService"},{"label":"Shell scalar observation","source":"shell.qml","marker":"gitConflictLoading: gitHost.window ? (gitHost.window.tomographGitConflictLoading ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\""},{"label":"Shell scalar observation","source":"shell.qml","marker":"gitConflictBusy: gitHost.window ? (gitHost.window.tomographGitConflictBusy ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\""}]},
    {"id":"git-change-transfer","label":"Git Change Transfer","domain":"Git","source":"services/git/GitChangeTransferService.qml","kind":"Cold owner projection","owner":"widgets/GitW.qml / changeTransferService","detail":"Existing transfer preview and operation flags only; no source/target, patch or transfer receipt.","relationships":[{"label":"Existing GitW owner","source":"widgets/GitW.qml","marker":"id: changeTransferService"},{"label":"Shell scalar observation","source":"shell.qml","marker":"gitTransferPreview: gitHost.window ? (gitHost.window.tomographGitTransferPreview ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\""},{"label":"Shell scalar observation","source":"shell.qml","marker":"gitTransferBusy: gitHost.window ? (gitHost.window.tomographGitTransferBusy ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\""}]},
    {"id":"github-workflow-owner","label":"GitHub Workflow Owner","domain":"Git","source":"services/github/GitHubService.qml","kind":"Cold owner projection","owner":"widgets/GitW.qml / githubService","detail":"Existing workflow refresh, evidence, inspector, factory and operation flags only; no repository, run, logs, credentials or new workflow action.","relationships":[{"label":"Existing GitW owner","source":"widgets/GitW.qml","marker":"id: githubService"},{"label":"Shell scalar observation","source":"shell.qml","marker":"githubWorkflowRefresh: gitHost.window ? (gitHost.window.tomographGithubWorkflowRefresh ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\""},{"label":"Shell scalar observation","source":"shell.qml","marker":"githubWorkflowEvidence: gitHost.window ? (gitHost.window.tomographGithubWorkflowEvidence ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\""},{"label":"Shell scalar observation","source":"shell.qml","marker":"githubWorkflowInspector: gitHost.window ? (gitHost.window.tomographGithubWorkflowInspector ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\""},{"label":"Shell scalar observation","source":"shell.qml","marker":"githubWorkflowFactory: gitHost.window ? (gitHost.window.tomographGithubWorkflowFactory ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\""},{"label":"Shell scalar observation","source":"shell.qml","marker":"githubWorkflowAction: gitHost.window ? (gitHost.window.tomographGithubWorkflowAction ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\""}]},
    {"id":"github-projects-owner","label":"GitHub Projects Owner","domain":"Git","source":"services/github/GitHubProjectsService.qml","kind":"Cold owner projection","owner":"widgets/GitW.qml / githubProjectsService","detail":"Existing projects owner busy flag only; no project, organization, records or provider call.","relationships":[{"label":"Existing GitW owner","source":"widgets/GitW.qml","marker":"id: githubProjectsService"},{"label":"Shell scalar observation","source":"shell.qml","marker":"githubProjectsBusy: gitHost.window ? (gitHost.window.tomographGithubProjectsBusy ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\""}]},
    {"id":"github-work-items-owner","label":"GitHub Work Items Owner","domain":"Git","source":"services/github/GitHubWorkItemsService.qml","kind":"Cold owner projection","owner":"widgets/GitW.qml / githubWorkItemsService","detail":"Existing issue and pull request list flags only; no records, comments, repository names or new read.","relationships":[{"label":"Existing GitW owner","source":"widgets/GitW.qml","marker":"id: githubWorkItemsService"},{"label":"Shell scalar observation","source":"shell.qml","marker":"githubIssuesBusy: gitHost.window ? (gitHost.window.tomographGithubIssuesBusy ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\""},{"label":"Shell scalar observation","source":"shell.qml","marker":"githubPullsBusy: gitHost.window ? (gitHost.window.tomographGithubPullsBusy ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\""}]},
    {"id":"github-repository-profile","label":"GitHub Repository Profile","domain":"Git","source":"services/github/RepositoryProfileService.qml","kind":"Cold owner projection","owner":"widgets/GitW.qml / repositoryProfileService","detail":"Existing profile and review owner busy flags only; no repository identity, contents, profile or authority.","relationships":[{"label":"Existing GitW owner","source":"widgets/GitW.qml","marker":"id: repositoryProfileService"},{"label":"Shell scalar observation","source":"shell.qml","marker":"githubRepoProfileBusy: gitHost.window ? (gitHost.window.tomographGithubRepoProfileBusy ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\""},{"label":"Shell scalar observation","source":"shell.qml","marker":"githubRepoReviewBusy: gitHost.window ? (gitHost.window.tomographGithubRepoReviewBusy ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\""}]},
    {"id":"weather-dossier-archive-store","label":"Weather Dossier Archive","domain":"Weather","source":"services/weather/WeatherDossierArchiveStore.qml","kind":"Shell-owned instance","owner":"shell.qml / weatherDossierArchive","detail":"The Weather dossier archive's storage state; no reports, paths or dossier content.","relationships":[{"label":"Shell owner","source":"shell.qml","marker":"id: weatherDossierArchive"},{"label":"Shell scalar observation","source":"shell.qml","marker":"weatherDossierStorage: weatherDossierArchive.storageState"}]}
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
        "sway-display-settings":"DISPLAY_SETTINGS",
        "software-update-offers":"UPDATE_OFFERS",
        "task-production-startup-gate":"TASK_STARTUP",
        "social-identity-store":"SOCIAL_IDENTITY",
        "social-account-details-store":"SOCIAL_ACCOUNT",
        "finance-budget":"FINANCE_BUDGET",
        "finance-market":"FINANCE_MARKET",
        "finance-crawl":"FINANCE_CRAWL",
        "finance-sec":"FINANCE_SEC",
        "finance-sec-document":"FINANCE_SEC_DOCUMENT",
        "finance-sec-price":"FINANCE_SEC_PRICE",
        "telemetry-health-producer":"TELEMETRY_HEALTH",
        "app-support-health-producer":"APP_SUPPORT_HEALTH",
        "notification-persistence-health":"NOTIFY_HEALTH",
        "resource-pressure-producer":"PRESSURE_ALERT",
        "hifi-cue-route":"HIFI_CUE",
        "hifi-layout-store":"HIFI_LAYOUT",
        "hifi-desktop-media-bridge":"HIFI_DESKTOP_MEDIA",
        "forest-preferences":"FOREST_PREFS",
        "forest-inventory":"FOREST_INVENTORY",
        "forest-residency":"FOREST_RESIDENCY",
        "hospital-doctor-runtime":"HOSPITAL_RUNTIME",
        "hospital-persistent-dispatch":"HOSPITAL_DISPATCH",
        "hospital-room-report-reader":"HOSPITAL_REPORT",
        "hospital-report-catalog":"HOSPITAL_REPORT_CATALOG",
        "hospital-assignment-service":"HOSPITAL_ASSIGNMENT",
        "time-machine-save-bridge":"TIME_SAVE",
        "time-machine-capture":"TIME_CAPTURE",
        "time-machine-store":"TIME_STORE",
        "time-machine-review":"TIME_REVIEW",
        "time-machine-restore":"TIME_RESTORE",
        "network-link-policy":"NETWORK_LINK",
        "network-internet-policy":"NETWORK_INTERNET",
        "audio-output-policy":"AUDIO_OUTPUT",
        "hardware-nameplate-cache":"HARDWARE_NAMES",
        "apollo-song-layout":"CORD_LAYOUT",
        "hifi-managed-library":"HIFI_LIBRARY",
        "hifi-managed-radio":"HIFI_RADIO",
        "hifi-managed-optical":"HIFI_OPTICAL",
        "hifi-headless-media-controllers":"HIFI_CONTROLLERS",
        "appcontrol-file-owner":"APP_FILES",
        "appcontrol-remote-owner":"APP_REMOTE",
        "shelf-media-browser":"SHELF_MEDIA",
        "shelf-ordinary-browser":"SHELF_FILES",
        "shelf-file-edit":"SHELF_EDIT",
        "camera-workflow":"CAMERA_OWNER",
        "trash-gio-owner":"TRASH_GIO",
        "trash-archive-workflows":"TRASH_ARCHIVE",
        "trash-research-owner":"TRASH_RESEARCH",
        "company-vector-sidecar":"COMPANY_VECTOR",
        "company-hub-store":"COMPANY_HUB",
        "company-vector-bridge":"COMPANY_BRIDGE",
        "social-external-header":"SOCIAL_HEADER",
        "social-browser-inspection":"SOCIAL_BROWSER_READ",
        "git-control-reader":"GIT_CONTROL",
        "git-repository-owner":"GIT_REPOSITORY",
        "git-history-owner":"GIT_HISTORY",
        "git-blame-owner":"GIT_BLAME",
        "git-changes-owner":"GIT_CHANGES",
        "git-branch-workspace":"GIT_BRANCH_WORKSPACE",
        "git-repository-snapshot":"GIT_SNAPSHOT",
        "git-operation-recovery":"GIT_RECOVERY",
        "git-conflict-editor":"GIT_CONFLICT",
        "git-change-transfer":"GIT_TRANSFER",
        "github-workflow-owner":"GITHUB_WORKFLOW",
        "github-projects-owner":"GITHUB_PROJECTS",
        "github-work-items-owner":"GITHUB_WORK_ITEMS",
        "github-repository-profile":"GITHUB_REPO_PROFILE",
        "knowledge-execution":"KNOWLEDGE",
        "weather-cache-store":"WX_CACHE", "weather-place-cache-store":"WX_PLACE_CACHE", "weather-history-store":"WX_HISTORY", "weather-event-archive-store":"WX_EVENT_ARCHIVE", "weather-dossier-archive-store":"WX_DOSSIER_ARCHIVE",
        "connections-broker":"CREDENTIAL_PROBE", "git-journal-client":"GIT_JOURNAL", "widget-geometry-store":"GEOMETRY_STORE", "sway-output-observer":"OUTPUT_OBSERVER",
        "cherry-development-runtime":"CHERRY_RUNTIME", "hyper-voice-session":"VOICE_SESSION", "hyper-voice-mode-coordinator":"VOICE_MODES", "weather-radio-owner":"WEATHER_RADIO", "hub-application-audio":"APP_AUDIO",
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
