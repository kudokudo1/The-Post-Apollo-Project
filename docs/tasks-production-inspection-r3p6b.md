# TASKS R3p.6b // Installed production session inspection

## IMPLEMENTATION
The installed unprivileged host gains explicit --inspect. It uses the same release/activation pins, frozen source and independent baseline validation as --serve. It observes working database and history identity, checks an existing owner lock without creating one, refuses a competing owner, reads the ledger in read-only SQLite mode, and shares recovery classification with writer admission. The first inspection may observe the exact origin without creating an owner ledger or lock; absence is rechecked. Existing cooperating owners exclude inspection. A future serve revalidates under the exclusive lock.

Results distinguish INITIAL_REVIEW, CLEAN_REVIEW, OWNER_EXIT_REVIEW, INTERRUPTED_BASELINE, and INTERRUPTED_SUCCESSOR_UNATTRIBUTED. Divergence is refused. All results are unconfirmed; no write readiness, saved acknowledgment, replay or attribution. No task text or paths are returned. No logical data or ledger mutation; SQLite may manage its normal read-side WAL/SHM bookkeeping.

## HOW TO USE
Source-only. The future startup adapter calls the installed --inspect action, displays the observed identity/status and obtains an explicit exact review before --serve. No automatic confirmation. No live installation, migration or activation authorized here.

## VERIFY
Extend disposable installed-host qualification for missing/revoked activation, initial observation without owner artifacts, competing owner refusal, actual clean and killed sessions, pending baseline, synthetic pending successor using actual prior and final identities, unreserved successor refusal, and frozen source change. CI pending.

## WATCH OUT FOR
The successor reservation fixture models the after-commit crash ledger; it is not an actual timed crash. Observation is not a lock retained through human review or a write authorization. No legacy startup switch yet; do not deploy. Same-user malicious code remains outside the approved cooperative threat model.

## NEXT
Connect persistent fail-closed startup selection and production native transport to the existing singleton; provide explicit review UI and integrated disposable qualification. Preserve original JSON and prevent fallback after migration.
