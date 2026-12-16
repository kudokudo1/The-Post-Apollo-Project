# Knowledge integration // milestone tracker

Updated 2026-12-16. Status is evidence-based; completed means the stated milestone gate, not final acceptance of the whole system. 8/15 milestones native-accepted or complete (53.3% by count, not effort; historical K4c CI exception resolved at K4d.1). K3a/b are substeps of K3; K4a–e are counted separately. Update this file at milestone boundaries, with PR, CI, native evidence, remaining gaps and next action.

| ID | State | Scope / completion gate | Evidence / next |
|---|---|---|---|
| K0 | COMPLETE (audit) | Architecture and ownership inventory | Prior Scribes audit; see [PLAN](PLAN.md). |
| K1 | COMPLETE (inventory) | Selected canonical sources and pinned manifest | 19 Markdown + 18 SVG; Forest connector not established. |
| K2 | COMPLETE (merged/native preparation) | Exact pinned local snapshot, tamper refusal, no overwrite | [#3374](https://github.com/kudokudo1/The-Post-Apollo-Project/pull/3374); operator built 37 files and read AGENTS successfully. |
| K3 | COMPLETE (operator native accepted) | Syntagma/Soul local reader and shared contextual diagnostics | [#3385](https://github.com/kudokudo1/The-Post-Apollo-Project/pull/3385), [#3462](https://github.com/kudokudo1/The-Post-Apollo-Project/pull/3462), [#3489](https://github.com/kudokudo1/The-Post-Apollo-Project/pull/3489). Native 6/6 below. |
| K4a | COMPLETE (source audit) | Reconcile Notes, Projector/Prism/Soul/Atlas, Tomograph and shared components | Findings in PLAN; Forest/Trash follow-up source reviews recorded. |
| K4b | COMPLETE (merged/CI) | Shared inert formatter; unchanged Notes limits/output, separate knowledge bound | [#3530](https://github.com/kudokudo1/The-Post-Apollo-Project/pull/3530), merge e839e992e2ec27bac8dc6a63b49ae462441c52ea; 3/3 workflows passed. No UI change. |
| K4c | COMPLETE (native accepted; later CI green) | Mount selectable full-length formatted presentation, raw fallback, preserve geometry and diagnostics | [#3546](https://github.com/kudokudo1/The-Post-Apollo-Project/pull/3546), merged; native 6/6. Original CI 4/5; subsequent K4d.1 Soul contract green. Historical exception retained below. |
| K4d | COMPLETE (K4d.1–4 native accepted) | Outline, navigation memory, bounded search and stable source references | K4d.1 [#3571](https://github.com/kudokudo1/The-Post-Apollo-Project/pull/3571) merged, CI 4/4, native 5/5; K4d.2 [#3583](https://github.com/kudokudo1/The-Post-Apollo-Project/pull/3583) and K4d.3 [#3588](https://github.com/kudokudo1/The-Post-Apollo-Project/pull/3588) merged, CI 5/5 each, combined native 6/6; K4d.4 [#3618](https://github.com/kudokudo1/The-Post-Apollo-Project/pull/3618) merged, CI 5/5, native 6/6; Projector repair accepted. Preserve full source, heading identity and query scope; no silent indexing. |
| K4e | IMPLEMENTED (merged/CI; native pending) | Verified local SVG resolution | [#3672](https://github.com/kudokudo1/The-Post-Apollo-Project/pull/3672) merged, CI 5/5; native SVG verification pending. Search styling #3690 merged, CI 4/4; native review pending. |
| K5 | IN PROGRESS (K5c merged; K5d delivered; acceptance pending) | Shared owner-mediated knowledge retrieval service | K5a list/read [#4010](https://github.com/kudokudo1/The-Post-Apollo-Project/pull/4010) and search [#4020](https://github.com/kudokudo1/The-Post-Apollo-Project/pull/4020) merged CI 2/2 each; K5b [#4025](https://github.com/kudokudo1/The-Post-Apollo-Project/pull/4025) and native recovery [#4035](https://github.com/kudokudo1/The-Post-Apollo-Project/pull/4035) merged; recovery CI 3/3, native PASS; K5c [#4055](https://github.com/kudokudo1/The-Post-Apollo-Project/pull/4055) merged CI 5/6 (Atlas resize/Shelf failures outside migration); desktop reader acceptance pending. K5d [owner handoff](https://github.com/kudokudo1/The-Post-Apollo-Project/issues/3681#issuecomment-7764578395) delivered; acknowledgement and external release HOLD. |
| K6 | IN PROGRESS (K6b merged; K6c.1 merged; K6c.2 candidate; K6d stacked candidate) | Tomograph observations | K6a #4071 merged CI 4/4; K6b #4077 merged; knowledge/native accounting checks passed, six broader workflows failed. K6c.1 #4078 merged CI 5/5; manual resource presentation #4081 CI knowledge/native green, broader failures and merge pending; K6d interval candidate stacked on #4081. No content, paths or errors in telemetry. |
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

## K4c native acceptance and CI exception

Operator reported all six PASS on 2026-12-10: AGENTS formatted headings and paragraphs; selectable/copyable text; original Markdown in RAW SOURCE; CONTROL-SURFACES through final section; Soul diagnostics preserve document/scroll; Notes and Soul artwork unchanged.

PR #3546 merged at `68ec7a52608abaf7afe94e49233acccdbf2996ce`. Head `00b42b2c4896272f36f0b1fffb98b149c42ade7f` has four successful workflows (snapshot, grammar, live widget registry/Atlas, TASKS source inventory). [Prism Soul origins contract](https://github.com/kudokudo1/The-Post-Apollo-Project/actions/runs/48607654925/job/149370956422) reports 9 pass / 2 fail: Artifact chapter order and subject navigation assertions. The new knowledge presentation test passes. Failures concern existing Soul assertions; exact ownership/cause reconciliation remains outstanding. Do not weaken or delete assertions or revert another owner's artwork. Native acceptance is recorded separately from this CI exception; not a full green release claim.

## K4d.1 native acceptance and CI reconciliation

PR [#3571](https://github.com/kudokudo1/The-Post-Apollo-Project/pull/3571) merged at `0085f4c0aeb00fe2a8edc66e40fcc53196edf3d3`. Head `690821e34348d40d94b22733efcddc88c11a1e36` has 4/4 successful workflows: [Prism Soul origins](https://github.com/kudokudo1/The-Post-Apollo-Project/actions/runs/48631367035), [Live widget registry and Prism Atlas](https://github.com/kudokudo1/The-Post-Apollo-Project/actions/runs/48631366897), [Meta Apollo Grammar](https://github.com/kudokudo1/The-Post-Apollo-Project/actions/runs/48631366865), [TASKS M11d](https://github.com/kudokudo1/The-Post-Apollo-Project/actions/runs/48631366802). The previously failing Soul suite now passes on the updated branch; the historical K4c failure is not erased.

Operator reported native 5/5 PASS: returning to a document restores its position; raw/formatted positions independent; leaving/reopening Syntagma preserves positions when reselecting; Soul diagnostics do not disturb position; INDEX refresh does not display stale document. Memory is session-only, bounded to 128 position keys per reader, scoped by source identity, revision and mode. No persistent storage or automatic retrieval introduced.

K4d.1 accepted; K4d remains in progress until outline, search and stable-reference gates complete. No change to 15-milestone denominator.

## K4d.2 / K4d.3 native acceptance

Operator reported combined native 6/6 PASS on 2026-12-11: TREE OF FILE displays hierarchical headings and navigates correctly; search returns relevant matching document lines; result selection opens exact source location; search remains within selected library; unmatched query returns zero results; existing reading memory and diagnostics still work.

- K4d.2 #3583 merged at `ce95d99a2c214144f6568cb57f1152c56f918320`; head `df8b212bcb83e14c2cd2093640b8d1714a201305`, CI 5/5 successful: [snapshot](https://github.com/kudokudo1/The-Post-Apollo-Project/actions/runs/48637608772), [Soul](https://github.com/kudokudo1/The-Post-Apollo-Project/actions/runs/48637608799), [Atlas](https://github.com/kudokudo1/The-Post-Apollo-Project/actions/runs/48637609136), [grammar](https://github.com/kudokudo1/The-Post-Apollo-Project/actions/runs/48637608812), [TASKS inventory](https://github.com/kudokudo1/The-Post-Apollo-Project/actions/runs/48637608735).
- K4d.3 #3588 merged at `5814dfd089284aaf93bbab32949a1fe1474409ad`; head `f5981c5016272f83b6e7245212e3879adf517e37`, CI 5/5 successful: [snapshot](https://github.com/kudokudo1/The-Post-Apollo-Project/actions/runs/48639280572), [Soul](https://github.com/kudokudo1/The-Post-Apollo-Project/actions/runs/48639280462), [Atlas](https://github.com/kudokudo1/The-Post-Apollo-Project/actions/runs/48639280341), [grammar](https://github.com/kudokudo1/The-Post-Apollo-Project/actions/runs/48639280381), [TASKS inventory](https://github.com/kudokudo1/The-Post-Apollo-Project/actions/runs/48639280519).

Outline: ATX headings, 512-row cap, exact raw source jumps. Search: explicit scoped literal queries, 120-character limit, 100 matching lines, verified source reread. No persistent index or new learning permissions. K4d.1–3 accepted; K4d.4 remains outstanding.

## K4d.4 verification interruption and Projector recovery

K4d.4 #3618 merged at `383c6a1802f6ee85ec41dc4786fe7852202916b5`, head `7b80f22ad6986038141e0f33d884084d2acdd271`, CI 5/5 successful. Native verification was interrupted by a blank Projector body after shared header enrollment #3621. Operator explicitly authorized incident repair. #3634 mounts existing Projector body in canonical managed host without shared component changes or reversal of header migration. Initial PR/push source contract runs each passed 55/56; corrected obsolete test_prism_index assertion rather than disabling tests. Repair merged at `e7080e71fa2ebf8489ffb803ac0f8cf7782b0a0d`, head `f1202c278037afb83c39033799a419bd649eceb3`, CI 6/6 successful, including [Projector contract](https://github.com/kudokudo1/The-Post-Apollo-Project/actions/runs/48948295183), [Soul contract](https://github.com/kudokudo1/The-Post-Apollo-Project/actions/runs/48948295207) and [Atlas](https://github.com/kudokudo1/The-Post-Apollo-Project/actions/runs/48948295103).

Operator native recovery 5/5 PASS on 2026-12-12: Projector contents visible, five main navigation modes work, Syntagma displays documents, Creator Soul displays artwork, Tesseract resizing works. Incident closed at operator verification level. Reference-specific acceptance was independently reported afterward, as recorded below. No knowledge runtime changes in incident repair.

## K4d.4 native acceptance

Operator reported native 6/6 PASS on 2026-12-12: REFERENCE displays verified document locator; SELECT TO COPY permits copying; valid pasted reference reopens document; heading reference returns to exact source line; changing revision or blob causes refusal; existing search, outline and reading memory remain functional.

PR #3618 CI evidence: [snapshot](https://github.com/kudokudo1/The-Post-Apollo-Project/actions/runs/48766133476), [Soul](https://github.com/kudokudo1/The-Post-Apollo-Project/actions/runs/48766133316), [Atlas](https://github.com/kudokudo1/The-Post-Apollo-Project/actions/runs/48766133551), [grammar](https://github.com/kudokudo1/The-Post-Apollo-Project/actions/runs/48766133379), [TASKS inventory](https://github.com/kudokudo1/The-Post-Apollo-Project/actions/runs/48766133315), all successful. All K4d substeps accepted. Reference locators do not grant authority or enroll future consumers; optional line identifies last explicit navigation target, not scroll position.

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

Next checkpoint: K5a CI, K5b shared execution; K4e native verification remains outstanding. K4d complete; 8/15 major milestones accepted or complete. Documentation itself does not authorize additional integration or source mutation.
