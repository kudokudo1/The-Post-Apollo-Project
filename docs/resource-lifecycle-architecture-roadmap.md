# Post Apollo // Resource lifecycle architecture and roadmap
Status: operator-directed bounded development, 2026-12-15. Production activation and final acceptance remain separate.
Pilot: GitW. Current merged first-use page implementation: #3998. Reported workstation baseline approximately 2 GB, after GitW approximately 10 GB; attribution and measurement method not independently verified.

## Governing contract
Minimum necessary resource residency. Separate identity, persistent state, demand-driven services, disposable presentation and task-dependent execution. Closing a UI must not discard drafts, cancel unrelated authorized work, or retain unnecessary delegates. Unopened pages must not construct heavy objects; large inventories must virtualize visual delegates. Bound caches, queues and polling. Every resource has an owner, purpose and retirement path. Preserve security, visual language, existing action authority and accessibility. No duplicate lifecycle authority or collectors.

Extend components/LazyWidgetHost.qml and existing diagnostics rather than replace them. Host states: dormant, constructing, hydrating, active, quiescing, retiring, failed/recoverable. Use generation identity to reject stale callbacks, serialize transitions and handle rapid reopening. Keep lightweight launcher and state independent of UI. Policies: resident (justified permanent), temporary (retire idle presentation), hybrid (retain only leased services), isolated (optional independent process). Service leases identify owner, reason and lifetime; active operation retirement is separate from UI retirement. Persist required state before destroying presentation; failed preservation blocks retirement and reports why.

## Compatibility and safety
Read docs/window-opening-lifecycle-pilot.md: Git and Hospital unmap/remap trials failed in operator testing, exact cause unverified. Preserve existing native mapping and input mask until separately qualified. LazyWidgetHost documents Qt 6.11 shader teardown risk; audit SafeDropShadow and related effects. Prefer retiring inner content while retaining minimal native chassis if necessary. Never assume object destruction immediately returns allocator RSS. No universal unload toggle, no forced GC or allocator tuning as substitute for evidence. Independent processes are an option only after cost and IPC review.
Coordinate with docs/cpuplus-appcontrol-resource-optimization-roadmap.md and existing Hospital #3245 owners; this program extends widget residency, does not supersede telemetry/graph ownership.

## Roadmap
| Phase | Deliverables | Proposed owner |
|---|---|---|
| R1 observation | R1a widget/resource inventory; R1b baseline and repeated-cycle measurement; R1c existing diagnostics integration | Resource intelligence |
| R2 host | R2a lifecycle states/policies/compatibility; R2b progressive construction/cancellation; R2c safe retirement/reopen/failure; R2d resource leases | Lifecycle core |
| R3 rendering | R3a effect inventory; R3b safe detachment wrappers; R3c native cycle/monitor/GPU qualification | Rendering |
| R4 efficiency | R4a virtualized lists; R4b bounded incremental models; R4c demand-driven computation | Widget owners |
| R5 continuity | R5a state classification; R5b separation/versioned restoration; R5c interrupted-work recovery | Widget owners |
| R6 services | R6a consumer demand; R6b bounded subprocesses/cancellation; R6c cache limits/freshness/pressure | Service owners |
| R7 isolation | R7a comparative costs/IPC; R7b optional isolated pilot; R7c crash/orphan recovery | Separately assigned |
| R8 adoption | Individually qualify simple widgets, large utilities, persistent productivity tools, Forest/media and remaining components | Widget owners + independent reviewer |

Proposed roles are not live registration. Existing ownership wins; verify main, active PRs, Hospital checkpoints and Syntagma protocols before edits. No global migration until pilot qualification. R4 can proceed independently of host teardown; shared interface changes require coordination. Independent reviewer checks evidence; operator retains merge/deployment/final acceptance.

## GitW pilot
G1 local page lazy loading (#3998 merged, performance unverified); G2 GitHub page lazy loading; G3 remote branch virtualization (immediate priority); G4 remaining heavy lists; G5 progressive first open; G6 draft/state separation; G7 rendering teardown qualification; G8 interface retirement; G9 service/cache optimization; G10 native performance qualification.
G3 preserves row identity, order, selection, scrolling, keyboard and exact delete confirmation/authority; no remote deletion or branch cleanup authorized. Keep backend data available, only bound visual objects. G8 must preserve active Git/GitHub operations and drafts. No workstation changes without approval.

## Measurement and acceptance
Use matched pinned source, hardware, shell process birth identity, dataset, workload and sampling windows. Record cold/warm first frame, input-ready, data-ready, close-visible and retirement times separately; report median/p95 and worst stalls over repeated cycles. Measure RSS/PSS/private memory, swap, CPU, process creation, GPU where available, object/delegate counts and service activity; do not attribute aggregate process bytes to individual widgets without evidence. Compare baseline, open peak, settled open, post-close at 1/5/30 seconds and repeated cycles; isolate unrelated activity. Report unavailable readings, allocator retention and native crashes. Initial aspirational targets: first frame 150 ms, basic interaction 300 ms, cached page 500 ms, close 100 ms, idle retirement 1 s; recover 90% then 98% of incremental memory where safe and measurable. Not current results or universal hard guarantees.
Qualification: unrequested pages absent; bounded delegates; no lost drafts; correct active operations; no orphan workers; stable rapid close/reopen; rendering/focus parity; measured memory recovery and responsiveness; existing regressions pass; diagnostics available; independent review and operator acceptance. Test synthetic large inventory, model refresh, selection, action confirmation, empty/error state, rapid transitions, interrupted save, operation continuation and crash recovery. No real destructive actions in fixtures.
Expose lifecycle state, durations, observed counts, leases and failures via existing DiagnosticWidgetLifecycle adapter and CPU++ surfaces, subject to ownership. No fabricated per-widget byte estimates.

## Recovery
Read Syntagma AGENTS.md and relevant OPERATE protocols including COMMAND-ENVIRONMENT.md. Keep checkpoint links, exact head/base, files owned, tests and pending decisions in PR/Hospital records. Report implementation, source tests, native tests, desktop evidence and operator acceptance separately. This document is proposed program architecture, not authority for production changes or new staff registration.

## December 24 // startup and first-open pilot

The operator observed an approximately 44 s overall restart. The current native log shows 23 s between launch and Configuration Loaded, not individual widget construction. Test fixtures are scanned at boot (95 scanner warnings within the first second; not the primary measured stall).

WidgetStartupCoordinator is the shared post-rail preparation boundary. It checks both output-matched dock frame submissions before dispatching bounded preparation jobs. App Control prepares only its asynchronous QML component, without instantiating the native window, view services or delegates. Its existing exact route/open owner still decides when to instantiate. Speculative failure cannot block later user demand. Explicit cold selection suppresses preparation; opt-in prewarm retains its existing role. Hospital Attention Git discovery moves from hidden startup to its existing Attention entry/refresh path. Its evidence service remains independent.

WidgetLifecycleTiming is a passive adapter for App Control, Finance and Git. It records cold/warm open request, mount, first eligible submitted frame and close with mounted/unmounted state. Git and App Control additionally gate the frame on existing content readiness; Finance's frame is presentation-only. These are not claims of network readiness, memory return or physical display scanout. Logs: qs log --log-times | rg WIDGET_LIFECYCLE. Shell event-loop and rails-rendered times start at coordinator construction, not process birth; retain the launch log or startup overlay for end-to-end measurement.

Next: measure repeated cold/warm starts on the operator machine; extend deferred scenes and services to eager widgets in dependency order; separate heavy data and visual retirement from retained native windows. Keep active operations, saved state, permissions and hardware/port identity intact. Avoid globally unloading shader-backed native windows: the previous Git/Hospital trial crashed. Extend existing Git page retirement, bounded SSD read-model caches and validated inner-page cleanup; measure close-visible and settled PSS/RSS separately.

The pilot does not claim a faster total boot, first-open target or memory recovery until desktop measurement, and does not yet migrate all widgets.
