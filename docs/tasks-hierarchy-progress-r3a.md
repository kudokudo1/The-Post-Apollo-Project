# TASKS R3a // Hierarchy and derived progress rehearsal

Patient: The-Post-Apollo-Project. External Hospital-compatible DOC, live assignment/lease not verified. Pinned starting main: 9b62504b6f5164ceab66cac80a8d7ca9a35cfb13.

## IMPLEMENTATION
The active version-3 JSON policy has stable task and project IDs, one projectId per task, boolean done, priority, description, dueDate, timestamps and optional noteOrigin. Existing clone deliberately drops unknown fields. Adding parentId to live JSON without a versioned migration would therefore risk losing relationships. The existing unified project model v2 and record-authoritative SQLite v2 are separately versioned candidates, not active writers.

R3a is a disposable read-only projection over the actual validated v3 policy plus synthetic parent/child edges. The edges are test inputs, not a sidecar or storage design. The proposed hierarchy uses one parent per task, within the same existing project (including unassigned), refuses missing references, cycles, duplicate parents and depth beyond eight edges. Groups are derived from presence of children. Only leaves count; each counts exactly once. Parent stored done remains untouched and is shown separately from computed completion. Empty project progress is null, not 100%. No persisted percentage.

## HOW TO USE
No desktop change. CI runs the test-only fixture against the real legacy policy and reruns model and writer inventory regressions.

## VERIFY
Tests cover flat parity, nested rollup, completion changes, invalid references/cycles, depth, empty groups, immutable source and provenance. Exact-head CI and native acceptance not yet established.

## WATCH OUT FOR
These are provisional semantics, not a selected storage format. A task becoming a group can change the denominator and derived completion. A parent becoming a leaf again needs an explicit completion policy. No canceled/blocked/archived/weighted states are introduced. Project nesting, distinct bucket identity, ordering, moving subtrees, safe deletion, import hierarchy, revision conflicts and actual database migration are still open. No cross-project hierarchy or automatic cascade.

## CHECKLIST
- [x] Inspect live JSON model, import provenance and SQLite candidate.
- [x] Isolated hierarchy/leaf projection and negative cases.
- [ ] CI and operator review of proposed semantics.
- [ ] Decide bucket/project hierarchy, group conversion and deletion semantics.
- [ ] Design versioned persistence and reversible migration with existing storage owners.
- [ ] Native UI and shared projection integration.

## NEXT
R3b: reconcile hierarchy record types, stable ordering, mutation rules and storage migration with M10h/M10l; obtain operator decisions on empty groups, status/weight policy, group completion and deletion before implementing production mutations. R4 nested import must share the same hierarchy authority.

## DECISIONS
No production policy, UI, live JSON, SQLite, Connections, or host changes. No automatic activation or new writer. Eight-edge limit and single-project leaf-only rollup are explicit test proposals rather than canonical operator decisions.
