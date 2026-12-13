# AI Connections III.5i // Exact release intent

**State:** nonauthorizing request normalization; production HOLD. Builds on #3703 (merged, 5/5 workflows passed). Operator-delegated Notes/Connections integration custody does not establish independent protected host, recipient or consent authority.

The actual local review now produces a separate, bounded release-intent object containing contract, capability, exact note/revision, saved source hash, ordered selected fields, proposed seconds, one use, requested adapter, purpose and explicitly unverified audience. The local title and body are not carried. This object is sensitive metadata, not a public payload. It is not sent to a remote assistant or protected host. Existing preview check correlates its response to both the local request ID and unchanged normalized intent; no additional button or preview step.

The existing Python capability catalog validates the closed intent shape, reuses its exact operation argument validation, and produces a SHA-256 digest of canonical normalized bytes. It always returns allowed false, or rejects malformed input. The digest is only a correlation commitment: it is neither a protected original operation ID nor an authenticated receipt, currentness assertion, consent, replay fence, or grant. The backend parser is currently exercised by joined tests, not connected to a live host. Historical fixture semantics remain untouched.

## Existing protected dependencies inspected

At main 6c52d088da8474b24f6a2e9006623746034db872: ForestC5AuthorityBoundary.py (55949fd1) is deny-only; ForestC5NativeDisclosureHandoffPreflight.py (76a31650) compares untrusted claims; the B6 protected consumption RFC (91ff7b57) requires independent issuer, actual recipient, exact original consent, durable spend and egress fencing. HospitalNativeIssuerService.py (ec4ef7be) is Room-specific and requires independent consent; TimeWC5SpendFenceReference.py (abf8f053) is CI-only, purpose-specific. None is a transferable Notes grant. Do not add a second signer, local grant ledger or pretend these existing hold paths are protected approval.

## Verification and next

Joined tests run actual JS saved review/intent policy through Python parser for all 45 field/duration combinations, verify distinct normalized digests, reject extra identity/grant fields, malformed data, duplicates and invalid scope, and keep production gate closed. Native graphical acceptance of #3702/#3703 still outstanding. This change does not implement approval, expiration, revocation or single-use settlement: independent authority is missing. Next requires a real protected origin/recipient and consent custodian, exact original attempt admission, durable spend-before-egress and revocation ordering, or explicit operator selection of a narrower disposable test boundary. Do not silently weaken required trust.
