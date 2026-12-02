# Post Apollo // Adaptive self-observation V0

**State:** PROPOSED — operator requested preservation, not implementation authorization.
**Date:** 2026-12-02
**Owner:** Post Apollo technical architecture; future CPU++ / Fluoroscope integration owners to coordinate.
**Scope:** Desktop-wide internal resource accounting and adaptive diagnostics; read-only measurement, not resource-control authority.

## Motivation and provenance

The Dec 1 desktop freeze case (HOSPITAL-REPORT-2026-12-01-desktop-freeze.md, operator/Claude investigation) identified a per-PID subprocess storm. [P1.1 #3315](https://github.com/kudokudo1/The-Post-Apollo-Project/pull/3315) replaced the census with a bounded reader. Operator reported 473 PID advances/s before, 36/s after, and 38 task creations/s via /proc/stat; <20/s target remains unmet. These were separate short samples, not a controlled matched benchmark. On Dec 2 Quickshell PID 1096384 showed 143 stable threads over 25 seconds, PSS 6117154 KiB and private dirty 6049444 KiB. Large anonymous mappings were observed; specific allocation ownership and a memory leak are NOT established. The case motivates internal accounting without making the monitor itself another source of pressure.

Extends the existing [CPU++/App Control resource optimization roadmap](../../docs/cpuplus-appcontrol-resource-optimization-roadmap.md), especially G4/G5/G8 and measurement transparency. Reuse existing collection/history/graph and diagnostic facilities where suitable; do not create parallel production collectors. [Hospital #3245](https://github.com/kudokudo1/The-Post-Apollo-Project/issues/3245) is the historical coordination pointer, not a new assignment.

## 1. Identity and attribution

Use stable owner IDs for widgets, services, reusable components, algorithms/functions, workers, storage and runtime subsystems. Give significant caches, buffers, models, timers, listeners, recurring operations and workers bounded subordinate IDs; distinguish component type from instance, operation, requester and executor. Shared work is counted once, with consumer relationships separately represented. Do not instrument every line or generate unbounded IDs from arbitrary payloads.

Track launches/lifetimes, execution and queue timing, invocation counts, cache entries/estimated bytes/evictions, history capacity, object lifecycle, signal/timer activity, I/O, network and rendering where measurable. Instrumentation must update compact counters in-process, not spawn a helper or write a log per event. Independent Linux and runtime observations reconcile totals, with explicit UNATTRIBUTED residuals, coverage and quality. QML identity alone cannot measure exact per-component memory or CPU in one process; distinguish measured, estimated, unavailable and stale. Do not subtract incompatible measures or double count shared allocations. Never collect sensitive payloads merely to identify activity.

## 2. Six independent policies

| Policy | Required contract |
| --- | --- |
| Activation | When observation is required; baseline, demand, anomaly and incident triggers |
| Resolution | Effective sampling interval, aggregation, precision, source and freshness |
| Retention | Fixed capacities, expiry, ownership, rollup and release |
| Budget | Per-owner and global limits for memory, CPU/time, event rate, I/O, workers and diagnostic overhead |
| Stability | Hysteresis, dwell time, cooldown, transition rate limits and coalescing |
| Lifecycle | Reuse, suspend, release, cancellation and bounded restart; no duplicate in-flight work |

## 3. Adaptive observation and pre-event history

Opening a menu activates display and can request detail; it must not be the sole trigger for collection. Maintain a cheap always-on baseline of essential health signals, even when all relevant widgets are closed. Optional idle instruments can remain dormant. Use deterministic anomaly rules first: memory growth, launch-rate spikes, stalls, repeated errors, cache pressure, expensive operations. Raise detail for the affected ownership/dependency chain rather than the entire desktop.

Illustrative states (names, cadences and thresholds require qualification):
- DORMANT: optional collection suspended, essential baseline unaffected.
- WATCH: cheap baseline counters and bounded rolling history.
- ALERT: targeted increased observation when anomaly persists.
- FOCUS: bounded detailed observation from user demand or elevated risk.
- CAPTURE: preserve bounded pre-event history and collect a limited post-event window.

Capture is a flight recorder, not an unlimited log. Record triggers, state changes, timestamps, coverage, missed events and reasons for degradation. A crash may erase RAM-only history; bounded durable incident records or an independently supervised recorder are candidates requiring separate privacy, persistence and overhead review. Data never collected cannot be reconstructed retroactively.

## 4. Retention and shared ownership

Overwrite latest values; increment counters in place; use fixed-capacity circular buffers for recent history; aggregate old intervals into bounded min/max/mean/count/total summaries as appropriate to metric type. Preserve spikes, gaps and observation time. Use short high-resolution and longer low-resolution tiers, with globally bounded series count, cardinality and bytes (not just per-series sample limits). Detailed traces expire; incident slots and persistent storage have explicit quotas. Avoid repeated whole-array copies, per-frame allocations, duplicated histories and hidden rendering. One authoritative owner per measurement; consumers request demand/cadence and read shared data or bounded snapshots. Keep App Control and CPU++ presentation lifecycles independent.

## 5. Anti-thrashing and self-protection

Prefer a retained lightweight collector with adjustable cadence to repeated construction/destruction. Reuse timers, connections, worker resources and allocated storage where justified. Expensive idle resources can be released after a bounded grace period; retained memory counts against budget. No overlapping requests, unbounded queues or retry storms. Use separate escalation/recovery thresholds, minimum dwell and recovery windows, cooldown, transition rate limits, coalesced requests and a shared demand arbiter. A user opening/closing repeatedly should not churn the backend. Urgent pressure can override ordinary dwell rules to shed optional work immediately; essential safety and baseline paths remain protected. Bound re-escalation after shedding.

Avoid positive feedback: if monitoring increases load, do not respond by increasing tracing indefinitely. Global resource pressure and instrumentation's own cost constrain escalation. Drop optional detail, downsample, refuse new trace requests or expire captures before exceeding approved budgets. Expose dropped samples and reasons; do not fabricate zero or freshness. Measure transition counts, allocation/CPU costs, queue depth, diagnostic CPU/RAM/I/O and actual coverage. Budgets on stored data alone do not bound Qt/native/graphics allocation; independent process measurements are required.

## 6. Presentation and verification

CPU++ internal drill-down and Fluoroscope are candidate consumers of the same accounting owner. Show actual measured values, ownership, requester/executor, current state, historical context, budget utilization, quality, source, sample age, and unexplained residuals. Existing Soul measurement transparency applies. Hidden views do not render; opening them reads existing history. No automatic process mutation or privileged actions.

Proposed staged work (not assigned):
1. Inventory existing owner IDs, collectors, history banks, lifecycle and diagnostics; establish matched baseline of monitor overhead and coverage.
2. Pilot fixed-capacity in-process counters and global budgets in a narrow service/widget seam; validate ownership and no double counting.
3. Add deterministic state machine and bounded flight recorder; simulate oscillation, anomaly, rapid menu toggles, pressure and recovery.
4. Expose read-only CPU++/Fluoroscope projections and explicit unknowns; compare both consumers to independent Linux/runtime observations.
5. Qualify long runs and staged adoption with affected owners.

Acceptance gates: bounded cardinality and bytes under millions of events, wrap/gap/expiry correctness, no duplicate collectors, no overlap, no unbounded retry or transition rate, no growth attributable merely to elapsed time, hidden-view behavior, pre-trigger history preserved at recorded resolution, bounded incident capture, stable resource pressure behavior, matched CPU/PSS/private-memory/task-creation/frame-latency before/after, independent review and operator desktop acceptance. Test repeated open/close and prolonged operation including the prior seven-day failure horizon. Exact budgets and thresholds must come from measurements and operator review, not illustrative chat values. No claim of complete attribution, zero overhead or leak freedom from short tests.

## Authority

Documentation only. No production implementation, runtime activation, new permission, merge, installation or change to existing surgery scopes is implied. Future workers must recheck current source and concurrent ownership, reuse existing seams, and obtain a bounded assignment. Final DONE belongs to the operator.
