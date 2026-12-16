# K5b // Local shared execution candidate

Baseline 0edf16c00b399757b02283855bf4eb2b0c274d5f. K5a list/read #4010 and reviewed search #4020 merged, CI 2/2 each. K5b adds a dormant QML singleton and pure request policy; K5c will migrate the two Projector readers after lifecycle qualification. No current consumer or shell import is changed.

- Single in-flight request, no queue, explicit local reader names, monotonic session correlation ID (not authentication). Fixed five operations, internally derived XDG root, no arbitrary command/path or build operation. New read-exact CLI validates scope/revision/blob against owner manifest and verifies source bytes.
- One demand-loaded Process and collectors, single-shot deadline. Accept stdout, stderr and exit in any order, ignore duplicate or stale callbacks, publish only after all three settle. Cancel/timeout discard collected data and wait for settlement. A backend that never settles remains fail-closed, not available for a competing request; termination/startup behavior needs native qualification. Worker/collectors destroyed before result delivery; no retained body in singleton. Result only on trusted local shell signal, not a protected channel. UI owns any retained display data.
- Response validation: bounded UTF-8, scoped catalog identities, search response/query/scope, asset identity/base64/geometry. Read exact integrity verified by Python. StdioCollector accumulates output before validation; fixed trusted helper limits normal outputs, not a hostile-process memory boundary. Counts/last bytes/outcome are session scalars, not CPU/RAM metrics. No background polling or process on idle. Existing Projector worker remains until K5c.
- No external API, authorization, protected scope, egress, learning, caches, synchronization or source changes. K5a owner acquisition remains internal; this service is the local viewer execution path, not Connections release.
- Node contract tests cover event permutations, stale/duplicate, cancellation, fixed commands and actual manifest identities; Python tests exact read. Native QML load, process startup/termination/stream drain, memory and reader migration are outstanding. K4e native verification still pending.

## Native witness recovery

#4025 merged at 14175449a9ba9ff8b037a0c37a8d3a4f9d58111b. Three workflows passed; [native run 49652729325](https://github.com/kudokudo1/The-Post-Apollo-Project/actions/runs/49652729325) failed after configuration loaded, without assertion or completion markers. Suspected default log filtering of console.log, not confirmed. Use console.warn as in existing Tomograph witness, print exit code and require every named step plus all 11 settlements. No weakening of checks or production changes. Native qualification remains outstanding until rerun succeeds.

## K5c reader migration candidate

#4035 merged at 5705584841b6f3c10d0f35a0fa7ab29dad101bf6, CI 3/3 including native execution run 49737773708. Both reader instances now request the shared singleton with fixed client IDs, exact identity for read/asset, local request-token correlation, hide/destruction cancellation. No separate Process, collector or deadline per reader. Preserve existing view, search catalog membership checks, line jumps, formatting, diagnostics and reading memory. Native reader interaction and actual memory measurements remain outstanding. No change to Connections authorization.

## K5c merged / K5d delivered

#4055 merged at 97bc96a92fcaecd295b515a83c5ca4e251593373, CI 5/6. Knowledge native execution passed; this does not test actual Projector interaction. Atlas run 49744005892 failed shared resize assertion and missing Shelf registration, neither changed in #4055. Desktop acceptance and RAM measurements outstanding. K5d owner handoff delivered at #3681 comment 7764578395; acknowledgement pending, external release HOLD.

## K6a inventory-only candidate

Catalog entry identifies the actual singleton and consumer source. No evidence shortcut, no shell wiring or owner observation instantiation; unknown health remains unknown. K6b activity and K6c/d measurements remain separately coordinated. The catalog is not a live service census.
