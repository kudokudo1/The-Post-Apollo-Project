# CPU++ and App Control: shared resource optimization direction

**Operator approved:** 2026-11-29  
**Coordination and successor checkpoint:** [Hospital #3245](https://github.com/kudokudo1/The-Post-Apollo-Project/issues/3245)

## Objective

Reclaim CPU, memory and UI responsiveness for Forest, Hospital and background services. Make efficiency an inherited property of shared infrastructure, not an independent optimization project for every widget. Preserve Post Apollo's visual language, functionality and measurement accuracy.

## Target architecture

Linux kernel (/proc, /sys, cgroups) -> shared unprivileged demand-driven telemetry engine -> bounded history storage -> shared graph engine -> CPU++, App Control, Apollo Hub and other consuming widgets.

Acquisition, retention and rendering are separate contracts. One authoritative collector and one history owner per measurement; consumers request appropriate data and cadence. Expensive measures such as PSS and USS are demand-driven, not blindly polled for every process. This does not authorize a new privileged service, changes to process controls, or immediate production replacement.

## Roadmap and ownership

| Stage | Deliverable | Lead |
| --- | --- | --- |
| G1 | Isolated graph and shell performance measurements | App Control performance DOC with diagnostics owner and backend successor |
| G2 | Suspend offscreen rendering, animation and duplicate allocation | App Control performance DOC |
| G3 | Batched trace, fill and glow renderer; compare alternatives with evidence | App Control performance DOC |
| G4 | Bounded circular history storage, with consistent consumer snapshots | Backend successor |
| G5 | Persistent unprivileged telemetry worker, compact batches and shared acquisition | Backend successor |
| G6 | Optimize/cache visual effects without visual regressions | App Control performance DOC |
| G7 | Expanded Hunter resource families after foundation qualification | Backend successor for telemetry; Hunter UI owner for presentation |
| G8 | Adopt validated infrastructure throughout Post Apollo | Joint, with affected widget owners |

Nurse 2 independently reviews resource budgets, safety, verification and ownership. The existing KILL control owner retains process mutation/action ownership. The diagnostic owner investigates the common early event-loop stall. Operator retains merge and final desktop acceptance authority. This document establishes direction, not live Hospital registration or deployment permission.

## Acceptance and interfaces

- Preserve visual language, colors, illumination, trace, fill, scrolling, history length and measurement precision. Do not fabricate samples or hide unavailable/stale readings.
- Preserve process birth identity, units, timestamps, ordering and current safety/action boundaries. Treat process display identity separately from action authorization.
- Keep queues, caches and history bounded. No duplicate production collectors or unnecessary offscreen work.
- G4: prove sample and consumer-contract parity, startup, wraparound, churn, missing samples, PID reuse, selected/favorite identities, COMBI alignment, snapshot isolation, allocation and copy/GC improvements. Fixed-capacity storage is a candidate technique, not permission to alter public measurement semantics.
- G5: verify against disposable real processes and current acquisition behavior. Cover Linux permissions, parsing failures, exits, PID reuse, backpressure, cancellation, worker death/restart, explicit unavailable states, cadences and fallback. Keep current collectors authoritative until a staged replacement is qualified. Do not run competing production acquisition paths.
- G3: compare Canvas or native Qt scene graph using matched desktop CPU, RAM and frame-time evidence and visual acceptance. Reduced object counts alone do not prove CPU savings.
- Report implementation, source/native CI, actual desktop measurements and operator acceptance separately. Do not infer memory leaks from aggregate RSS.
- Before editing a shared interface, verify current main, active branches, ownership, and agree the boundary with the other owner. No repeat preliminary approval for bounded development; no implied merge, installation, protected actions or production activation.

## Recovery checkpoint (2026-11-29)

Main observed at 45460a907fa1ac2959e89b2bbe3926e605ad8fd7.

| Milestone | Evidence |
| --- | --- |
| P1–P3 | #3212/#3216 hidden KILL, #3221/#3222 hidden Favorites, #3225 COMBI timers, #3227 inactive results, #3231 inactive ordering; merged scoped repairs |
| P4a | [#3240](https://github.com/kudokudo1/The-Post-Apollo-Project/pull/3240), head 80390d168871a5023efa3881b3462d4b61de63ea; open, returned 20/20 CI; mutually exclusive shared/legacy row allocation and lazy mini renderer |
| P4b | [#3243](https://github.com/kudokudo1/The-Post-Apollo-Project/pull/3243), head 1802b507cdb1ff178b80afe4fc444b33ae5425a8; open, returned 5/5 CI; one Canvas trace surface candidate, native disposable rendering witness passed |

The operator's isolated 30-second CLOSED/APPS/KILL captures used the same shell PID/start identity. Approximate steady CPU 24.6/26.2/99.2%; largest stalls 2934/3107/3034 ms; completion late 3118/3896/8180 ms. All failed. KILL mini-history revision publication consumed 901 ms over 18 recorded events. Installed commit was not supplied. The common early stall and large aggregate shell RSS remain unresolved, separate from renderer attribution. See #3231, #3240 and Hospital #3245.

G1 partial; G2 advanced; G3 candidate native CI passed; G4/G5 authorized for bounded development; G6 partial; G7/G8 later integration. These are not completion percentages or live qualification.

## Next actions

Backend successor reads Syntagma AGENTS.md and relevant OPERATE protocols, verifies the current branch/owner state, and records a G4/G5 checkpoint in Hospital #3245. Begin with the actual history producer/reader contract and a bounded circular storage candidate. G5 design/preflight can proceed without overlapping edits. Coordinate with App Control performance DOC before changing shared consumer interfaces. App Control performance DOC continues renderer and presentation work; both preserve current process control authority.

The G-series is the official umbrella direction; existing P-series checkpoints remain valid. Update Hospital #3245 for decisions, handoffs and unresolved dependencies. No independent duplicate graph engine or collector is authorized.

## Operator extension: measurement transparency and Soul controls (2026-11-29)

Measurement accuracy is a permanent instrument capability, not merely a parity test or temporary calibration milestone. Each resource instrument must expose a contextual help, live reader and quick settings surface through the existing SoulButton/SoulPopup chassis. Begin with CPU++/App Control shared process telemetry; design the contract for later G8 adoption. Preserve AppControl's original compact KILL presentation and CPU++ advanced workspace; no visual retirement or redesign is authorized by this extension.

### Measurement contract

- Canonical resource/metric ID, subject identity and scope, source, raw units and observation, calculation/version, displayed unit, normalization, precision/resolution and limitations.
- Monotonic observation start/end and rate interval, arrival/publication time and measured presentation latency where available; distinguish requested cadence, effective cadence, sample age and render animation. A timestamp not actually observed is unavailable, never invented.
- Explicit observed/estimated/warming/stale/unavailable status. Preserve missing data as missing. Never fabricate fresh zeros. Histories retain time semantics and graph axes/scaling are disclosed; no silently relabeling a transformed value.
- Process CPU: distinguish elapsed-window core-equivalent utilization (can exceed 100%), whole-host capacity share, and lifetime average. Document actual available logical CPUs and affinity/quota scope if supported; no silent cap or fallback substitution. CPU tick resolution is not a guarantee of accuracy.
- Memory: distinguish RSS, PSS, USS, VSZ, swap and system available-memory accounting. Report shared-page double counting and approximation limits. Expensive PSS/USS only on bounded explicit demand; permission-denied remains unavailable.
- I/O: distinguish kernel storage-byte counters, logical I/O and device throughput; use actual observation interval. Hunter COMBI is a versioned derived score, never a physical measurement.
- Independently calibrate against raw kernel observations and controlled disposable workloads, not only old implementation parity. Check rate windows, rounding, unit conversion, multicore saturation, PID reuse, denied reads, stalls, graph scaling and consumer consistency.

### Measurement Soul surface

Reuse existing SoulButton, SoulPopup and semantic resource colors. No new popup chassis or independent collector. Instrument context selects metric and subject; changing selection must not leak stale readings or settings. Preserve fixed controls and localized scrolling, existing resize/close behavior.

| Section | Required content |
| --- | --- |
| LIVE READER | Current value/unit, source, subject, age, effective interval, observation status; actual raw counters and formula available in details |
| HELP / DEFINITION | Plain-language meaning, scope, limits, example, differences from related metrics |
| QUICK SETTINGS | Supported representation/unit, bounded sampling interval, Live/Pause/Manual or existing play/pause/stop controls as applicable, graph scale/window and reset to defaults |
| DIAGNOSTICS | Collection/publish/display timing when measured, dropped/late observations, source health, last verification and explicit unavailable data |

Controls are proposed interface requirements, not permission to invent working settings or freely increase polling. Distinguish presentation-only conversion/scale from shared acquisition changes; shared settings explicitly disclose affected consumers and effective cadence, enforce resource budgets and existing authority. No automatic expensive probe, privilege escalation, or process mutation from opening Soul. Persist only authorized validated preferences through existing settings ownership. Pause/manual behavior must distinguish local presentation from global collection; never stop unrelated consumers. Exact ranges, layout, stale thresholds and persistence policy need operator/design qualification. The user-facing contract must not claim a value is calibrated until evidence exists.

### Delivery and ownership

- G5m1: measurement catalog, typed observation provenance, independently verified formula/units and monotonic timing contract (backend DOC).
- G5m2: bounded shared settings and reader interfaces, demand arbitration, freshness/status and history semantics (backend DOC with diagnostics owner).
- G5m3: contextual Soul content and controls in CPU++ and restored AppControl, reusing existing components (coordinate UI/KILL owner; no unilateral edit).
- G5m4: controlled-workload calibration, native consumer consistency, stale/denied/fallback tests, operator desktop acceptance.
- G8: inherit validated reader/help/settings capability across resource instruments, with affected widget owners.

G5 persistent worker and measurement transparency proceed together; legacy parity remains a regression check, not ground truth. Keep production collector authority unchanged until qualified. Record all ownership and qualification checkpoints in Hospital #3245.
