# Knowledge integration // milestone tracker

Updated 2026-12-10. Status is evidence-based; completed means the stated milestone gate, not final acceptance of the whole system. 6/15 milestones complete (40% by count, not effort). K3a/b are substeps of K3; K4a–e are counted separately. Update this file at milestone boundaries, with PR, CI, native evidence, remaining gaps and next action.

| ID | State | Scope / completion gate | Evidence / next |
|---|---|---|---|
| K0 | COMPLETE (audit) | Architecture and ownership inventory | Prior Scribes audit; see [PLAN](PLAN.md). |
| K1 | COMPLETE (inventory) | Selected canonical sources and pinned manifest | 19 Markdown + 18 SVG; Forest connector not established. |
| K2 | COMPLETE (merged/native preparation) | Exact pinned local snapshot, tamper refusal, no overwrite | [#3374](https://github.com/kudokudo1/The-Post-Apollo-Project/pull/3374); operator built 37 files and read AGENTS successfully. |
| K3 | COMPLETE (operator native accepted) | Syntagma/Soul local reader and shared contextual diagnostics | [#3385](https://github.com/kudokudo1/The-Post-Apollo-Project/pull/3385), [#3462](https://github.com/kudokudo1/The-Post-Apollo-Project/pull/3462), [#3489](https://github.com/kudokudo1/The-Post-Apollo-Project/pull/3489). Native 6/6 below. |
| K4a | COMPLETE (source audit) | Reconcile Notes, Projector/Prism/Soul/Atlas, Tomograph and shared components | Findings in PLAN; Forest/Trash follow-up source reviews recorded. |
| K4b | COMPLETE (merged/CI) | Shared inert formatter; unchanged Notes limits/output, separate knowledge bound | [#3530](https://github.com/kudokudo1/The-Post-Apollo-Project/pull/3530), merge e839e992e2ec27bac8dc6a63b49ae462441c52ea; 3/3 workflows passed. No UI change. |
| K4c | IMPLEMENTED (branch; verification pending) | Mount selectable full-length formatted presentation, raw fallback, preserve geometry and diagnostics | Shared formatter, selectable read-only text, raw source toggle; CI and native long-document/scroll/selection tests pending. |
| K4d | PLANNED | Outline, navigation memory, bounded search and stable source references | Preserve full source, heading identity and query scope; no silent indexing. |
| K4e | PLANNED | Verified local SVG resolution | No arbitrary files/network; validate asset safety, identity and bounds. |
| K5 | PLANNED | Shared owner-mediated knowledge retrieval service | Audit Forest/Connections contracts; explicit request lifecycle, cancellation, stale responses, access/retention/learning separation; no always-on poll. |
| K6 | PLANNED | Tomograph observations | Coordinate owner, scalar state/history; measured resource evidence only. |
| K7 | PLANNED | Notes references and lifecycle integration readiness | Coordinate Notes and Trash owners, no duplicate database; metadata/retention/recoverability contracts. No deletion by generic knowledge reader. |
| K8 | PLANNED | Forest/Hospital authorized retrieval and Maple integration | Audit actual interfaces; Mycelial scope, Cedar protection, explicit learning/refinement and sharing gates; no automatic Syrup feeding. |
| K9 | PLANNED | Controlled synchronization | Source freshness, reviewed revisions, recoverable replacement and rollback; no auto overwrite. |
| K10 | PLANNED | Authorized editing and lifecycle operations | Owner-specific review, conflict detection, reversible patches, recoverability, explicit destructive approval; no blanket grants. |

## K3 native acceptance

Operator reported all six PASS: AGENTS displays text; Soul opens standard contextual menu; exit code 0; integrity verified; Tesseract resizes Soul; closing Soul preserves document and scroll. Snapshot at the shared XDG data root described in README; no rebuild required for this checkpoint.

## K4b CI evidence

- [Apollo Hub B8 local Notes contracts](https://github.com/kudokudo1/The-Post-Apollo-Project/actions/runs/48567685551): success.
- [Meta Apollo Grammar](https://github.com/kudokudo1/The-Post-Apollo-Project/actions/runs/48567685459): success.
- [Notes N3a record storage rehearsal](https://github.com/kudokudo1/The-Post-Apollo-Project/actions/runs/48567685476): success.

## Cross-system audit gates (not extra completed milestones)

| Area | State | Remaining |
|---|---|---|
| Notes/To-Do | Source inspected | Production storage/recovery and owner coordination |
| Projector/Prism/Soul/Atlas | Source inspected | Preserve SC10J artwork; shared presentation tests |
| Tomograph | Source inspected | Knowledge catalog, observation and resource contracts |
| Trash++ | Source inspected | Full archive and owner-specific lifecycle integration |
| Original Forest Language / Maple | Relevant sections inspected | Original Core Design Doctrine and complete historical plan |
| Forest/Mycelium | Historical intent inspected | Current runtime and permission contracts |
| Hospital/Universal Connections | Room lifecycle source inspected | Protected native/runtime and general scoped retrieval contracts |
| Favorites | Not audited | Stable reference bookmarking |

## Working rules

At every boundary: record IMPLEMENTATION, HOW TO USE, VERIFY, WATCH OUT FOR, CHECKLIST, NEXT, DECISIONS as applicable. Distinguish source readback, CI, native verification and operator acceptance. Recheck latest main, concurrent work, scope and canonical Syntagma instructions. Never infer Hospital registration or permission. Keep unfinished work visible.

Next checkpoint: K4c CI, merge and native verification. Completion count remains 6/15. Documentation itself does not authorize additional integration or source mutation.
