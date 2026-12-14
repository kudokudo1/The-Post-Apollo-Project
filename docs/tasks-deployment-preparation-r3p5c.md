# TASKS R3p.5c // Initial deployment and offline preparation
Baseline f42925a59504ee7ee32a53be22d87cc94f488022; #3936 merged 22/22. Raw installed-host job 151609782574 confirmed R3P5B_INSTALLED_HOST_PASS. Operator approved source implementation only, not live installation, migration or activation.

## IMPLEMENTATION
Add a standalone initial release packaging tool with explicit file allowlist and target runtime pins. The administrator-reviewed install operation requires a separately reviewed exact bundle manifest SHA256, validates all captured bytes, refuses existing release/policy/activation, installs root-owned files exclusively and publishes the independent pin last. No privilege escalation, update, deletion, task data or activation. The installer itself must be independently reviewed and copied into an administrator-controlled location before privileged execution; a mutable user checkout is not a trusted installer.

The installed unprivileged host adds an explicit --prepare-offline data-directory and reviewed source SHA256 action. It reads only the named private JSON source, refuses an existing SQLite layout/activation, creates the exact production directory layout with immutable original byte backup, independent baseline and working SQLite databases, checks equality/empty history and rereads original bytes. Outputs an activation proposal and unconfirmed initial review, not an activation record. It does not start the writer. No automatic retry or cleanup of partial artifacts.

## HOW TO USE
Not authorized on the operator machine yet. CI runs the actual packaging, installation and preparation in a disposable Debian container. Future workflow: separately review exact bundle and target runtime pins; install trusted release after operator approval; close old shell; explicitly review source hash and offline migration; prepare; review counts and identities; separately authorize activation and new startup selection.

## VERIFY
Extend the existing installed-host test to use actual bundle/install/prepare instead of hand-constructing the release and candidate. Tests wrong digest, altered bundle, repeated install, stale source, repeated prepare, no activation created, exact proposal and independent readback; retains all existing actual production route, owner, pending record, restart and no-fallback tests. CI pending.

## WATCH OUT FOR
Offline condition is an explicit operator precondition, not a proven OS-wide freeze. The old shell must remain closed through the startup switch; no old-shell fallback after activation. Existing private directory and source mode requirements fail closed rather than changing permissions. Root installer relies on independently reviewed source, admin and system runtime trust, not a candidate signature. This initial installation refuses replacement; no release update or removal path. The activation record and persistent startup selection are not installed by either command. The current singleton still defaults to JSON, so do not use these commands against live data yet. No local permissions, installation, source access, migration or activation performed.

## NEXT
Production startup selection and reviewed session control, plus a safe activation/rollback procedure that prevents accidental legacy fallback on future restarts. Then operator approves actual local deployment and data migration separately.
