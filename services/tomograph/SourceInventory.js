// Immutable, source-only audit of a verified non-truncated Git tree.
// Not live discovery; no module import, activation or filesystem polling.
function audit() { return {
  "revision": "d978e1b8dea3d70cc49ef1519d5ccda577110594",
  "files": 977,
  "definitions": 296,
  "domains": [
    {
      "domain": "audio",
      "files": 7,
      "definitions": [
        "services/audio/ApplicationAudioService.qml",
        "services/audio/ApplicationAudioServiceProbe.qml"
      ]
    },
    {
      "domain": "company",
      "files": 6,
      "definitions": [
        "services/company/CompanyHubStore.qml",
        "services/company/CompanyVectorSidecarController.qml"
      ]
    },
    {
      "domain": "connections",
      "files": 53,
      "definitions": [
        "services/connections/ConnectionsBroker.qml",
        "services/connections/ConnectionsHostObservation.qml",
        "services/connections/ConnectionsRegistry.qml",
        "services/connections/ConnectionsRequestStatus.qml"
      ]
    },
    {
      "domain": "diagnostics",
      "files": 15,
      "definitions": [
        "services/diagnostics/CpuPlusDiagnostics.qml",
        "services/diagnostics/DiagnosticDumpResourceCapture.qml",
        "services/diagnostics/DiagnosticReportArchive.qml",
        "services/diagnostics/DiagnosticWidgetLifecycleAdapter.qml",
        "services/diagnostics/DiagnosticWorkflowStore.qml"
      ]
    },
    {
      "domain": "favorites",
      "files": 32,
      "definitions": [
        "services/favorites/FavoritesCollectionsStore.qml",
        "services/favorites/FavoritesDefaultStore.qml",
        "services/favorites/FavoritesService.qml",
        "services/favorites/FavoritesStore.qml",
        "services/favorites/FavoritesUnifiedCatalog.qml"
      ]
    },
    {
      "domain": "files",
      "files": 1,
      "definitions": [
        "services/files/FileService.qml"
      ]
    },
    {
      "domain": "finance",
      "files": 39,
      "definitions": [
        "services/finance/FinanceAllocationGateCheck.qml",
        "services/finance/FinanceAllocationWriteService.qml",
        "services/finance/FinanceAlphaVantageFreeService.qml",
        "services/finance/FinanceBankingBackupCandidateService.qml",
        "services/finance/FinanceBankingManualStore.qml",
        "services/finance/FinanceBankingPortableCandidateService.qml",
        "services/finance/FinanceBankingRevisionBridgeCandidate.qml",
        "services/finance/FinanceBudgetReadService.qml",
        "services/finance/FinanceCategoryGroupWriteService.qml",
        "services/finance/FinanceCategoryWriteService.qml",
        "services/finance/FinanceCrawlReadService.qml",
        "services/finance/FinanceFundingWriteService.qml",
        "services/finance/FinanceGlobalPriceService.qml",
        "services/finance/FinanceHouseholdPlanStore.qml",
        "services/finance/FinanceHouseholdReservePreferenceStore.qml",
        "services/finance/FinanceHouseholdScheduleStore.qml",
        "services/finance/FinanceLocalDraftStore.qml",
        "services/finance/FinanceMarketQuotaStatusService.qml",
        "services/finance/FinanceMarketReadService.qml",
        "services/finance/FinanceOpeningHistoryService.qml",
        "services/finance/FinanceResearchCandidateDraftService.qml",
        "services/finance/FinanceResearchCandidatePreviewService.qml",
        "services/finance/FinanceResearchInvestigationReadService.qml",
        "services/finance/FinanceResearchScratchEvidenceService.qml",
        "services/finance/FinanceSecDocumentReadService.qml",
        "services/finance/FinanceSecPriceReadService.qml",
        "services/finance/FinanceSecReadService.qml",
        "services/finance/FinanceStockDiscoveryService.qml",
        "services/finance/FinanceStockHistoryReadService.qml",
        "services/finance/FinanceTransactionWriteService.qml"
      ]
    },
    {
      "domain": "forest",
      "files": 15,
      "definitions": [
        "services/forest/ForestCapacityAdapter.qml",
        "services/forest/ForestInventoryAdapter.qml",
        "services/forest/ForestPreferenceStore.qml",
        "services/forest/ForestResidencyAdapter.qml"
      ]
    },
    {
      "domain": "git",
      "files": 27,
      "definitions": [
        "services/git/GitBlameService.qml",
        "services/git/GitBranchStackStore.qml",
        "services/git/GitBranchWorkspaceService.qml",
        "services/git/GitChangeTransferService.qml",
        "services/git/GitChangesService.qml",
        "services/git/GitConflictEditorService.qml",
        "services/git/GitHistoryAbsorbService.qml",
        "services/git/GitHistoryFoldService.qml",
        "services/git/GitHistoryService.qml",
        "services/git/GitHistorySplitLineService.qml",
        "services/git/GitHistorySplitPatchService.qml",
        "services/git/GitHistorySplitService.qml",
        "services/git/GitInteractiveRebaseService.qml",
        "services/git/GitInteractiveRebaseSessionService.qml",
        "services/git/GitLineTransferService.qml",
        "services/git/GitMapPageBridge.qml",
        "services/git/GitOperationJournalService.qml",
        "services/git/GitOperationRecoveryService.qml",
        "services/git/GitRepositoryService.qml",
        "services/git/GitRepositorySnapshotService.qml",
        "services/git/GitService.qml",
        "services/git/GitStackExecutor.qml",
        "services/git/GitStackPlanner.qml",
        "services/git/GitStackSubmitService.qml"
      ]
    },
    {
      "domain": "github",
      "files": 17,
      "definitions": [
        "services/github/GitEvidenceProvider.qml",
        "services/github/GitHubAccountProfileService.qml",
        "services/github/GitHubAttentionProvider.qml",
        "services/github/GitHubIssueLifecycleService.qml",
        "services/github/GitHubMergeQueueLifecycleService.qml",
        "services/github/GitHubMergeQueueProvider.qml",
        "services/github/GitHubProjectsService.qml",
        "services/github/GitHubPullRequestLifecycleService.qml",
        "services/github/GitHubPullRequestReviewThreadLifecycleService.qml",
        "services/github/GitHubPullRequestReviewThreadProvider.qml",
        "services/github/GitHubService.qml",
        "services/github/GitHubWorkItemsService.qml",
        "services/github/RepositoryProfileService.qml",
        "services/github/RepositoryProfileStore.qml",
        "services/github/WorkflowLibraryStore.qml"
      ]
    },
    {
      "domain": "hologram",
      "files": 2,
      "definitions": []
    },
    {
      "domain": "hospital",
      "files": 74,
      "definitions": [
        "services/hospital/HospitalAiProposalService.qml",
        "services/hospital/HospitalAssignmentService.qml",
        "services/hospital/HospitalAuditService.qml",
        "services/hospital/HospitalCertificationCoordinator.qml",
        "services/hospital/HospitalCertificationDriftService.qml",
        "services/hospital/HospitalCertificationService.qml",
        "services/hospital/HospitalChartService.qml",
        "services/hospital/HospitalChatActionService.qml",
        "services/hospital/HospitalContextService.qml",
        "services/hospital/HospitalDoctorNameService.qml",
        "services/hospital/HospitalDoctorRuntimeService.qml",
        "services/hospital/HospitalDoctorService.qml",
        "services/hospital/HospitalDoctorSuccessionCapabilityService.qml",
        "services/hospital/HospitalFirstBedProbeService.qml",
        "services/hospital/HospitalFloorService.qml",
        "services/hospital/HospitalGitHubOwnerService.qml",
        "services/hospital/HospitalHistoryService.qml",
        "services/hospital/HospitalIntercomService.qml",
        "services/hospital/HospitalInterpretationService.qml",
        "services/hospital/HospitalLiveDictationService.qml",
        "services/hospital/HospitalOperatingAuthorityService.qml",
        "services/hospital/HospitalPersistentDispatchService.qml",
        "services/hospital/HospitalPhoneService.qml",
        "services/hospital/HospitalProtectedDoctorNameService.qml",
        "services/hospital/HospitalProviderService.qml",
        "services/hospital/HospitalReceptionistService.qml",
        "services/hospital/HospitalRemoteWatcher.qml",
        "services/hospital/HospitalResponsibilityService.qml",
        "services/hospital/HospitalRoomBinService.qml",
        "services/hospital/HospitalRoomCheckpointService.qml",
        "services/hospital/HospitalRoomContinuityService.qml",
        "services/hospital/HospitalRoomConversationAdapter.qml",
        "services/hospital/HospitalRoomLifecycleService.qml",
        "services/hospital/HospitalRoomNameService.qml",
        "services/hospital/HospitalRoomPresenceService.qml",
        "services/hospital/HospitalRoomReportCatalogService.qml",
        "services/hospital/HospitalRoomReportService.qml",
        "services/hospital/HospitalRoomService.qml",
        "services/hospital/HospitalRoundsService.qml",
        "services/hospital/HospitalService.qml",
        "services/hospital/HospitalSpecialistRegistryService.qml",
        "services/hospital/HospitalSpeechInputService.qml",
        "services/hospital/HospitalWorkerAttachmentActionService.qml",
        "services/hospital/HospitalWorkerAttachmentPreviewService.qml",
        "services/hospital/HospitalWorkerTranscriptService.qml",
        "services/hospital/HospitalWorkforceRoomCreateService.qml"
      ]
    },
    {
      "domain": "hub",
      "files": 40,
      "definitions": [
        "services/hub/ApolloHubAudioStreamGate.qml",
        "services/hub/ApolloHubLiveBridge.qml",
        "services/hub/ApolloHubNotesStore.qml",
        "services/hub/ApolloHubStore.qml",
        "services/hub/ApolloHubTodoStore.qml",
        "services/hub/ApolloHubUptimeSource.qml",
        "services/hub/NotesJsonWriterBridge.qml",
        "services/hub/NotesRecordBridgeFixture.qml",
        "services/hub/NotesRecordEditorAdapter.qml",
        "services/hub/TaskEncryptedDraftHostBridgeM13k.qml",
        "services/hub/TaskEncryptedRecoveryBridgeM13i.qml",
        "services/hub/TaskSaveTicketFacadeM12o.qml",
        "services/hub/TaskSourceReceiptFacadeM13w.qml"
      ]
    },
    {
      "domain": "identity",
      "files": 32,
      "definitions": []
    },
    {
      "domain": "input",
      "files": 28,
      "definitions": [
        "services/input/CursorSettings.qml",
        "services/input/HardwareInventory.qml",
        "services/input/KeyboardLedObservation.qml",
        "services/input/KeyboardLockSettings.qml",
        "services/input/KittyScrollSettings.qml",
        "services/input/ScrollModeSettings.qml",
        "services/input/SwayScrollSettings.qml",
        "services/input/ZellijScrollSettings.qml"
      ]
    },
    {
      "domain": "kill",
      "files": 27,
      "definitions": [
        "services/kill/AppControlHubActionGate.qml",
        "services/kill/HunterOperationController.qml",
        "services/kill/KillDetailSession.qml",
        "services/kill/KillResourceEvidence.qml",
        "services/kill/KillStore.qml",
        "services/kill/SwayWindowInventory.qml",
        "services/kill/TaskGraphController.qml"
      ]
    },
    {
      "domain": "knowledge",
      "files": 7,
      "definitions": []
    },
    {
      "domain": "location",
      "files": 6,
      "definitions": [
        "services/location/PlaceLookupService.qml",
        "services/location/PlaceRegistry.qml"
      ]
    },
    {
      "domain": "media",
      "files": 4,
      "definitions": [
        "services/media/HeadlessMediaController.qml",
        "services/media/MprisPlaybackAdapter.qml"
      ]
    },
    {
      "domain": "memory",
      "files": 41,
      "definitions": [
        "services/memory/MemoryOperation.qml",
        "services/memory/MemoryQueueCheckpointAdapter.qml",
        "services/memory/MemoryQueueDesktopSession.qml",
        "services/memory/MemoryQueueHubBinding.qml",
        "services/memory/MemoryQueueSessionWatchdog.qml"
      ]
    },
    {
      "domain": "messaging",
      "files": 32,
      "definitions": [
        "services/messaging/SessionAdapter.qml",
        "services/messaging/SocialMessageRouter.qml",
        "services/messaging/adapters/BlueFerryAdapter.qml",
        "services/messaging/adapters/MessengerAdapter.qml",
        "services/messaging/adapters/SignalAdapter.qml",
        "services/messaging/adapters/TelegramAdapter.qml",
        "services/messaging/adapters/ViberAdapter.qml"
      ]
    },
    {
      "domain": "notifications",
      "files": 58,
      "definitions": [
        "services/notifications/AudioOutputHealthNotificationProducer.qml",
        "services/notifications/ClockAlarmNotificationActions.qml",
        "services/notifications/ClockAlarmNotificationProducer.qml",
        "services/notifications/CpuPlusFanHealthNotificationProducer.qml",
        "services/notifications/CpuPlusSystemNotificationProducer.qml",
        "services/notifications/CpuPlusTelemetryHealthNotificationProducer.qml",
        "services/notifications/CpuPlusThermalNotificationProducer.qml",
        "services/notifications/GitHubActionNotificationProducer.qml",
        "services/notifications/HospitalReportArrivalNotificationProducer.qml",
        "services/notifications/LocalGitJournalNotificationProducer.qml",
        "services/notifications/NetworkInternetHealthNotificationProducer.qml",
        "services/notifications/NetworkLinkNotificationProducer.qml",
        "services/notifications/NotificationsActionRouter.qml",
        "services/notifications/NotificationsConverter.qml",
        "services/notifications/NotificationsPersistenceHealthProducer.qml",
        "services/notifications/NotificationsService.qml",
        "services/notifications/NwsOfficialAlertNotificationProducer.qml",
        "services/notifications/ResourcePressureNotificationProducer.qml",
        "services/notifications/SoftwareUpdateOfferNotificationProducer.qml",
        "services/notifications/SolarReportNotificationProducer.qml",
        "services/notifications/SolarStormNotificationProducer.qml",
        "services/notifications/WeatherAqiNotificationProducer.qml",
        "services/notifications/WeatherReportNotificationProducer.qml",
        "services/notifications/mail/ProtonRelayPilot.qml"
      ]
    },
    {
      "domain": "phone",
      "files": 61,
      "definitions": []
    },
    {
      "domain": "prism",
      "files": 4,
      "definitions": []
    },
    {
      "domain": "projects",
      "files": 31,
      "definitions": [
        "services/projects/TaskFileViewGateM11e.qml",
        "services/projects/TaskFileViewHostBridgeM11g.qml",
        "services/projects/TaskJsonGateHostBridgeM11m.qml",
        "services/projects/TaskSqliteAdmissionRehearsal.qml",
        "services/projects/TaskSqliteReadBridge.qml",
        "services/projects/TaskSqliteSnapshotBridgeM10y.qml"
      ]
    },
    {
      "domain": "publisher",
      "files": 16,
      "definitions": [
        "services/publisher/PublisherAccessIntentStore.qml",
        "services/publisher/PublisherDraftStore.qml",
        "services/publisher/PublisherMediaStore.qml",
        "services/publisher/PublisherTemplateStore.qml"
      ]
    },
    {
      "domain": "remote",
      "files": 1,
      "definitions": [
        "services/remote/RemoteController.qml"
      ]
    },
    {
      "domain": "social",
      "files": 22,
      "definitions": [
        "services/social/SocialAccountDetailsStore.qml",
        "services/social/SocialIdentityStore.qml",
        "services/social/SocialLocalBranchLocationLinksStore.qml",
        "services/social/SocialLocalFunctionalReportingStore.qml",
        "services/social/SocialLocalOrganizationStructureStore.qml",
        "services/social/SocialLocalPortfoliosStore.qml",
        "services/social/SocialLocalUnitLocationLinksStore.qml",
        "services/social/SocialOrganizationDirectoryStore.qml",
        "services/social/SocialOrganizationLinksStore.qml",
        "services/social/SocialTrayBridge.qml"
      ]
    },
    {
      "domain": "sounds",
      "files": 3,
      "definitions": [
        "services/sounds/SoundLibraryService.qml"
      ]
    },
    {
      "domain": "speech",
      "files": 1,
      "definitions": [
        "services/speech/HyperVoiceService.qml"
      ]
    },
    {
      "domain": "system",
      "files": 22,
      "definitions": [
        "services/system/BaselinePilotOwner.qml",
        "services/system/FanControl.qml",
        "services/system/GraphHistory.qml",
        "services/system/HunterExecutor.qml",
        "services/system/HunterPresentation.qml",
        "services/system/ProcessControl.qml",
        "services/system/ProcessLimits.qml",
        "services/system/ProcessPresentationController.qml",
        "services/system/ProcessPresentationState.qml",
        "services/system/ProcessTelemetry.qml",
        "services/system/SwayWidgetHotkeyBootstrap.qml",
        "services/system/SystemTelemetry.qml",
        "services/system/TaskSafety.qml"
      ]
    },
    {
      "domain": "tesseract",
      "files": 9,
      "definitions": [
        "services/tesseract/SpatialRequestRouter.qml",
        "services/tesseract/SpatialWidgetRegistration.qml",
        "services/tesseract/SpatialWidgetRegistry.qml",
        "services/tesseract/SwayOutputObserver.qml",
        "services/tesseract/WidgetGeometryStore.qml"
      ]
    },
    {
      "domain": "time",
      "files": 159,
      "definitions": [
        "services/time/AlarmAudio.qml",
        "services/time/AlarmAudioV2.qml",
        "services/time/AlarmManagerService.qml",
        "services/time/AlarmNoteRecoveryService.qml",
        "services/time/AlarmService.qml",
        "services/time/AngelObservationsStore.qml",
        "services/time/TimeSettings.qml"
      ]
    },
    {
      "domain": "tomograph",
      "files": 6,
      "definitions": [
        "services/tomograph/OwnerReports.qml"
      ]
    },
    {
      "domain": "weather",
      "files": 79,
      "definitions": [
        "services/weather/AuroraService.qml",
        "services/weather/CelestialAnnualCalendarService.qml",
        "services/weather/CelestialNatalChartService.qml",
        "services/weather/CelestialTransitMatrixService.qml",
        "services/weather/CelestialTransitMultiService.qml",
        "services/weather/CelestialTransitTimelineService.qml",
        "services/weather/CelestialVisualService.qml",
        "services/weather/CoopsCoastalService.qml",
        "services/weather/FirmsHotspotService.qml",
        "services/weather/GdacsService.qml",
        "services/weather/GdeltArticleLocationService.qml",
        "services/weather/HmsSmokeService.qml",
        "services/weather/IauMeteorShowerService.qml",
        "services/weather/IssPassService.qml",
        "services/weather/KpForecastService.qml",
        "services/weather/MrmsRadarService.qml",
        "services/weather/NasaEclipseService.qml",
        "services/weather/NdbcMarineService.qml",
        "services/weather/NoaaScalesService.qml",
        "services/weather/NowcoastLightningService.qml",
        "services/weather/NwpsRiverService.qml",
        "services/weather/RainViewerRadarService.qml",
        "services/weather/SeismicService.qml",
        "services/weather/SolarCycleService.qml",
        "services/weather/SolarFlareService.qml",
        "services/weather/SpaceService.qml",
        "services/weather/StationDiscoveryService.qml",
        "services/weather/StationPublisherRssService.qml",
        "services/weather/SwpcAlertService.qml",
        "services/weather/UsnoCelnavService.qml",
        "services/weather/UsnoMoonService.qml",
        "services/weather/UsnoPlanetRiseSetService.qml",
        "services/weather/WeatherDossierArchiveStore.qml",
        "services/weather/WeatherEventArchiveStore.qml",
        "services/weather/WeatherHistoryService.qml",
        "services/weather/WeatherHomeFavoritesStore.qml",
        "services/weather/WeatherLiveHistoryStore.qml",
        "services/weather/WeatherPersistentCacheStore.qml",
        "services/weather/WeatherPlaceCacheStore.qml",
        "services/weather/WeatherService.qml",
        "services/weather/XrayFluxService.qml"
      ]
    }
  ]
}; }

function domainRows(snapshot,catalog) {
    const registered=new Set(catalog.map(row=>row.source));
    const reviewed=Object.assign(systemClassification(),killClassification(),weatherAudioClassification(),hubHospitalClassification());
    return snapshot.domains.map(group=>({domain:group.domain,files:group.files,definitions:group.definitions.length,registered:group.definitions.filter(path=>registered.has(path)).length,paths:group.definitions.map(path=>({path,catalogued:registered.has(path),classification:reviewed[path]||null}))}));
}

// Reviewed responsibilities from source bodies and shell/KillStore declarations.
// Ownership is a source reference, never a live-instance claim.
function systemClassification() { return {
  "services/system/SystemTelemetry.qml": {
    "kind": "Collector",
    "owner": "Shell / sharedSystemTelemetry",
    "purpose": "Reads system and thermal measurements; owns acquisition process and timer."
  },
  "services/system/ProcessTelemetry.qml": {
    "kind": "Collector",
    "owner": "Kill Store / two declared samplers",
    "purpose": "Collects process census, mini and selected-detail measurements."
  },
  "services/system/FanControl.qml": {
    "kind": "Actuator",
    "owner": "Shell / sharedFanControl",
    "purpose": "Owns guarded PWM writes and read-back reconciliation."
  },
  "services/system/ProcessControl.qml": {
    "kind": "Mutation helper",
    "owner": "Kill Store / controlBackend",
    "purpose": "Builds low-level process mutation commands; not a collector."
  },
  "services/system/ProcessLimits.qml": {
    "kind": "Actuator",
    "owner": "Kill Store",
    "purpose": "Owns resource-limit mutation queue and kernel readbacks."
  },
  "services/system/ProcessPresentationState.qml": {
    "kind": "History store",
    "owner": "Kill Store / two declared states",
    "purpose": "Retains rolling measurement histories and presentation revisions."
  },
  "services/system/ProcessPresentationController.qml": {
    "kind": "Controller",
    "owner": "Kill Store",
    "purpose": "Coordinates process operations and confirmation requests."
  },
  "services/system/TaskSafety.qml": {
    "kind": "Safety state",
    "owner": "Kill Store / safetyState",
    "purpose": "Retains runtime action-unlock state; does not send signals."
  },
  "services/system/HunterExecutor.qml": {
    "kind": "Execution engine",
    "owner": "Kill Store",
    "purpose": "Runs admitted Hunter operations and reports completion."
  },
  "services/system/HunterPresentation.qml": {
    "kind": "Interpretation helper",
    "owner": "Kill Store / two declared instances",
    "purpose": "Interprets retained measurements for presentation."
  },
  "services/system/GraphHistory.qml": {
    "kind": "Presentation helper",
    "owner": "Consumer mapping not audited",
    "purpose": "Shared graph geometry and history helpers; owns no telemetry source."
  },
  "services/system/BaselinePilotOwner.qml": {
    "kind": "Experimental collector",
    "owner": "Disposable pilot; not declared by shell",
    "purpose": "Explicitly gated disposable observation owner."
  },
  "services/system/SwayWidgetHotkeyBootstrap.qml": {
    "kind": "One-shot initializer",
    "owner": "Shell",
    "purpose": "Bounded startup hotkey installation helper; not periodic collection."
  }
}; }

function killClassification() { return {
  "services/kill/AppControlHubActionGate.qml": {
    "kind": "Action gate",
    "owner": "Kill Store",
    "purpose": "Typed process requests and guarded subprocess lifecycle."
  },
  "services/kill/HunterOperationController.qml": {
    "kind": "Controller",
    "owner": "Kill Store",
    "purpose": "Coordinates admitted Hunter targets and results."
  },
  "services/kill/KillDetailSession.qml": {
    "kind": "Session controller",
    "owner": "Kill Store / two declared sessions",
    "purpose": "Selects exact process identity and manages detail demand."
  },
  "services/kill/KillResourceEvidence.qml": {
    "kind": "On-demand read-only probe",
    "owner": "Consumer mapping not audited",
    "purpose": "Explicit resource capability inspection; no recurring collection."
  },
  "services/kill/KillStore.qml": {
    "kind": "Shared resource owner",
    "owner": "Shell admission",
    "purpose": "Owns process collection cadence and shared process-control state."
  },
  "services/kill/SwayWindowInventory.qml": {
    "kind": "Collector",
    "owner": "Kill Store",
    "purpose": "Read-only compositor snapshot and event listener."
  },
  "services/kill/TaskGraphController.qml": {
    "kind": "History controller",
    "owner": "Kill Store / two declared controllers",
    "purpose": "Retains and projects history; second controller delegates shared mini history."
  }
}; }

 // Source ownership grouping, not a runtime count or additive accounting model.
function ownerGroups() {
    const reviewed=Object.assign(systemClassification(),killClassification(),weatherAudioClassification(),hubHospitalClassification());
    const paths=Object.keys(reviewed).sort();
    const group=(label,match)=>({label,paths:paths.filter(path=>match(reviewed[path])).map(path=>({path,kind:reviewed[path].kind}))});
    const hub=row=>row.owner.startsWith("Hub /");
    const hospital=row=>row.owner.startsWith("Hospital /");
    const fixture=row=>row.owner==="Disposable probe"||row.owner==="Disposable fixture";
    const weatherShell=row=>row.owner.startsWith("Shell / weather")||row.owner==="Shell / spaceService";
    const audioShell=row=>row.owner==="Shell / team6AudioOwner";
    const weatherStation=row=>row.owner.startsWith("Weather Station /");
    const kill=row=>row.owner.startsWith("Kill Store")||row.kind==="Shared resource owner";
    const system=row=>(row.owner==="Shell"||row.owner.startsWith("Shell /"))&&!weatherShell(row)&&!audioShell(row);
    return [
        group("KILL STORE",kill),
        group("SHELL-OWNED SYSTEM COMPONENTS",system),
        group("OTHER / OWNERSHIP NOT ESTABLISHED",row=>!kill(row)&&!system(row)&&!weatherShell(row)&&!audioShell(row)&&!weatherStation(row)&&!hub(row)&&!hospital(row)&&!fixture(row)),
        group("SHARED WEATHER AND SPACE",weatherShell),
        group("WEATHER STATION",weatherStation),
        group("APPLICATION AUDIO",audioShell),
        group("STANDALONE VERIFICATION",fixture),
        group("APOLLO HUB AND LOCAL STORES",hub),
        group("HOSPITAL WIDGET INFRASTRUCTURE",hospital)
    ];
}

function weatherAudioClassification() { return {
  "services/weather/WeatherService.qml": {
    "kind": "Collector",
    "owner": "Shell / weatherService",
    "purpose": "Shared current weather, forecast and AQI acquisition."
  },
  "services/weather/SpaceService.qml": {
    "kind": "Collector",
    "owner": "Shell / spaceService",
    "purpose": "Shared geomagnetic and solar observations."
  },
  "services/weather/WeatherPersistentCacheStore.qml": {
    "kind": "Persistent cache",
    "owner": "Shell / weatherPersistentCache",
    "purpose": "Last-known provider payloads for operational fallback."
  },
  "services/weather/WeatherPlaceCacheStore.qml": {
    "kind": "Persistent cache",
    "owner": "Shell / weatherPlaceCache",
    "purpose": "Coordinate-scoped last-known data."
  },
  "services/weather/WeatherLiveHistoryStore.qml": {
    "kind": "History store",
    "owner": "Shell / weatherLiveHistory",
    "purpose": "Bounded chronology; no provider fetch or timer."
  },
  "services/weather/WeatherEventArchiveStore.qml": {
    "kind": "Archive store",
    "owner": "Shell / weatherEventArchive",
    "purpose": "Explicit provider-native event snapshots."
  },
  "services/weather/WeatherDossierArchiveStore.qml": {
    "kind": "Archive store",
    "owner": "Shell / weatherDossierArchive",
    "purpose": "Independent explicitly requested dossier archive."
  },
  "services/weather/CelestialVisualService.qml": {
    "kind": "On-demand calculation",
    "owner": "Weather Station / celestialVisualService",
    "purpose": "Explicit celestial calculation using existing local installation; no polling."
  },
  "services/weather/WeatherHomeFavoritesStore.qml": {
    "kind": "Bookmark store",
    "owner": "Weather Station / homeFavoritesStore",
    "purpose": "Local stable route and card identities."
  },
  "services/weather/WeatherHistoryService.qml": {
    "kind": "Demand-driven collector",
    "owner": "Weather Station / weatherHistoryService",
    "purpose": "Historical forecast acquisition when relevant HOME workspace is active."
  },
  "services/weather/SeismicService.qml": {
    "kind": "Demand-driven collector",
    "owner": "Weather Station / seismicService",
    "purpose": "Shared earthquake observations for GROUND and MAP."
  },
  "services/weather/NowcoastLightningService.qml": {
    "kind": "Demand-driven collector",
    "owner": "Weather Station / lightningService",
    "purpose": "Location-specific lightning-density image and frame cache."
  },
  "services/weather/NwpsRiverService.qml": {
    "kind": "Demand-driven collector",
    "owner": "Weather Station / riverService",
    "purpose": "Nearby river gauge and stageflow acquisition."
  },
  "services/audio/ApplicationAudioService.qml": {
    "kind": "Audio observation and actuator",
    "owner": "Shell / team6AudioOwner",
    "purpose": "Shared stream discovery and scoped mute/volume policies; policy-driven reconciliation."
  },
  "services/audio/ApplicationAudioServiceProbe.qml": {
    "kind": "Standalone verification",
    "owner": "Disposable probe",
    "purpose": "Explicit synthetic matching checks and one read-only discovery pass."
  }
}; }

function hubHospitalClassification() { return {
  "services/hub/ApolloHubLiveBridge.qml": {
    "kind": "Read-only bridge",
    "owner": "Hub / shell",
    "purpose": "Projects existing shared observations; owns an uptime reader and local timers, not duplicate weather or system subprocesses."
  },
  "services/hub/ApolloHubAudioStreamGate.qml": {
    "kind": "Action gate",
    "owner": "Hub / shell",
    "purpose": "Checks typed stream actions against shared Audio owner observations."
  },
  "services/hub/ApolloHubStore.qml": {
    "kind": "Layout store",
    "owner": "Hub / singleton",
    "purpose": "Watched layout configuration file; no live system data."
  },
  "services/hub/ApolloHubNotesStore.qml": {
    "kind": "Notebook store",
    "owner": "Hub / singleton",
    "purpose": "Local notebook state and explicit attachment operations through its writer bridge."
  },
  "services/hub/ApolloHubTodoStore.qml": {
    "kind": "Checklist store",
    "owner": "Hub / singleton",
    "purpose": "Local checklist writer; guarded and encrypted candidate gates disabled."
  },
  "services/hub/ApolloHubUptimeSource.qml": {
    "kind": "File reader",
    "owner": "Hub / live bridge",
    "purpose": "Reads procfs uptime every 60 seconds; no subprocess."
  },
  "services/hub/NotesJsonWriterBridge.qml": {
    "kind": "Storage worker bridge",
    "owner": "Hub / Notes Store",
    "purpose": "Single-flight notebook and attachment worker, without polling or retry."
  },
  "services/hub/NotesRecordEditorAdapter.qml": {
    "kind": "Experimental adapter",
    "owner": "Disposable fixture",
    "purpose": "Synthetic editor adapter; explicitly excluded from live shell."
  },
  "services/hospital/HospitalService.qml": {
    "kind": "Topology reader",
    "owner": "Hospital / HospitalW",
    "purpose": "Repository topology subprocess and completion parsing."
  },
  "services/hospital/HospitalDoctorRuntimeService.qml": {
    "kind": "Runtime control bridge",
    "owner": "Hospital / HospitalW",
    "purpose": "Selected session status, cancellation and explicit quick operations; not the worker execution engine itself."
  },
  "services/hospital/HospitalPersistentDispatchService.qml": {
    "kind": "Dispatch bridge",
    "owner": "Hospital / HospitalW",
    "purpose": "Dispatches to selected persistent worker sessions through subprocess requests."
  },
  "services/hospital/HospitalRemoteWatcher.qml": {
    "kind": "Demand-driven collector",
    "owner": "Hospital / HospitalW",
    "purpose": "Remote fingerprint checks with nominal 120-second interval; active binding requires open Hospital and idle integration."
  },
  "services/hospital/HospitalRoomService.qml": {
    "kind": "Integration controller",
    "owner": "Hospital / HospitalW",
    "purpose": "Room preparation, rehearsal and guarded integration subprocesses."
  },
  "services/hospital/HospitalRoomPresenceService.qml": {
    "kind": "Room observation",
    "owner": "Hospital / HospitalW",
    "purpose": "Selected branch presence and synchronization evidence."
  }
}; }
