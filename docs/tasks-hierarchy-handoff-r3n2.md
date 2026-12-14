# TASKS R3n.2 // Cooperative exclusive writer handoff rehearsal
Baseline 47b55cc9e0d04202a158247397e837e202fa1662; #3917 merged 16/16, native pre/post-commit recovery logs verified.

## IMPLEMENTATION
Reuse M10p's existing lifetime OS lock and durable epoch/freeze authority; do not change its production-false contract. A separate fixture coordinator gates real disposable JSON replacement and real schema-3 SQLite mutations. Freeze first, independently verify final JSON, migrate exact bytes, back up SQLite and review the exact revision/digests before admitting the candidate writer. Both writers are closed in the transition. No legacy fallback on any unconfirmed write or restarted owner.

## VERIFY
Four test groups exercise actual last JSON and first SQLite writes, preserved imported provenance, verified migration and backup, independent process lock contention, restart review, changed legacy source before and after admission. CI pending.

## WATCH OUT FOR
This tests cooperating fixture callers, not production FileView or a hostile same-UID process. The JSON fixture write is synchronous and does not prove native callback draining. The gate detects source changes at observed boundaries; cross-file atomicity and noncooperating-writer exclusion are not claimed. The durable admission evidence never revives authority after restart. No production file access, code installation, or activation.

## NEXT // Operator decision required for production source patch
M11t/M12c require separate scope before production adapter integration. Recommend initial local-only deployment with explicit operator-approved trusted local installation and cooperative writer threat model, no remote projects, no automatic fallback, no real-data migration or activation in the implementation PR. If hostile same-UID isolation is required, an administrator-controlled service/identity and protected data path must be designed separately. Existing trust governance choices are not implicitly accepted by this rehearsal.
