# TASKS R3p.6a // Reviewed activation publication

## IMPLEMENTATION
Initial administrator-only publication of the exact reviewed activation proposal from R3p.5c. Require separately reviewed proposal SHA256, root-controlled proposal location, strict schema and non-root target UID, exact installed release identity and runtime pins, full installed file inventory, and an exclusive new activation record. No user task directory is traversed by the privileged operation; the existing unprivileged host independently revalidates source, baseline, current identity and ownership. Publication is not writer launch, startup selection or recovery authorization. No replacement or automatic privilege escalation.

## HOW TO USE
Source-only milestone; do not run against the operator machine. The separately reviewed administrator-controlled deployment tool gains an explicit --activate-initial action accepting the exact root-controlled proposal file and reviewed SHA256. The old shell must remain closed through migration and startup selection. No live installation, migration or activation is authorized by this PR.

## VERIFY
Extend existing disposable installed-host CI: wrong digest, writable proposal, invalid UID/origin/path, wrong release, changed installed file and duplicate publication are refused. Exact proposal bytes and root ownership verified. No owner ledger before serve. Existing real installed-host operations and reviewed restart remain tested. CI pending.

## WATCH OUT FOR
Startup still defaults to legacy JSON and must not be used after actual activation. No operational deployment until persistent startup routing and fail-closed recovery are implemented. The operator must separately authorize live installation, migration and activation. A partially published record must fail closed; no automatic repair or overwrite. The administrator and OS are trusted; not a malicious same-UID security boundary.

## NEXT
Implement read-only exact review observation, persistent startup selection that cannot fall back after migration or activation failure, and reuse native transport for the installed production host. Qualify end-to-end in disposable environment before requesting live deployment.
