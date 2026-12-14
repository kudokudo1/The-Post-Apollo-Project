# TASKS R3m.4a // Independent interrupted write inspection
Baseline 23dcc5a79d6a4bc0d3269246f186230f453e4726. #3910 exact-head 13/13 PASS, including raw native Notes/recovery marker, still unmerged at preflight. This independent PR avoids its native host/bridge.

## IMPLEMENTATION
Read-only inspection compares a last-observed baseline (revision, full hierarchy digest, history digest) with independently reopened database/history. Distinguishes unchanged baseline, exact expected state without acknowledgment, immediate successor with matching historical baseline but no request attribution, divergence and invalid/corrupt evidence. Every outcome keeps draft, replay, write and acknowledgment disabled.

## VERIFY
Actual child process exits abruptly using os._exit at the existing SQLite before/after-commit fault boundaries. No success reply or Python finally cleanup. Separate expected-state rehearsal uses an independent online backup. Four regression groups cover unchanged state, committed successor, exact expected state, later competing write, corrupted history and malformed token. CI pending.

## WATCH OUT FOR
A database state match is not proof that this specific request committed or a UI saw its receipt. The fixture does not establish a durable request ID, production reservation, source identity or authorization; no automatic replay, re-admission, draft clearing or live restore. An unchanged observation does not exclude a future competing write. Native review/re-admission integration and dynamic folder selection remain outstanding.

## NEXT
After #3910 reaches main, integrate dynamic project binding. Connect explicit recovery review to the shared process without automatic retry; separately qualify production ownership/handoff and migration.
