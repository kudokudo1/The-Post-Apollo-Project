# PHONE // From protected reference wire to real Personal send

**Status: not yet connected.** The existing PHONE read permission is separate.
The installed BlueFerry 0.9.1 service exposes its own Messages1.Send method.
PA has the exact direct-recipient reply port, signed Identity preparation,
distinct Social/Notifications purpose, authenticated current-head wire, TLS
transport, continuity, challenge lease, original operation reservation and
outcome readback reference tests. None is a deployed positive authority.

Canonical governing decisions:
[PHONE send owner](../MODEL/contracts/social-phone-universal-send-owner-v1.md),
[independent custodian migration](connections-c3e-local-development-to-independent-custodian-migration.md),
[head wire](connections-phone-custodian-head-wire-v1.md) and
[challenge/recovery wire](connections-phone-custodian-challenge-wire-v1.md).

## Operator choice: which administration domain is trusted?

| Choice | Actual boundary | What it cannot promise |
| --- | --- | --- |
| Second Post Apollo PC / separately administered NAS compute (existing approved direction) | Independently administered authority process with scoped root/roles, history/key storage, current nonce and recovery ledger, own backup and recovery administration. The desktop has only enrolled public pins and protected authenticated TLS access. | A desktop-writable network share, ordinary same-admin VM/container or same-admin backup does not make history independent. |
| Main PC with isolated local authority (requires an explicit revised trust model) | Dedicated system service/UID and SELinux domain with root-owned immutable release, protected signing keys and state, authenticated native gateway/seat and scoped exact approval. The normal desktop user and other ordinary same-UID apps must not own authority state, key or command endpoint. | A trusted local administrator/root may replace executable/state and roll back both. TPM/HSM or encrypted backup alone does not establish independently monotonic current history. This cannot be called the existing independent-custodian architecture without actual proof. |

Neither option is a mere settings toggle; both need actual installed protected
owner behavior. No deployment or selection is inferred. For local authority the
operator must explicitly accept the revised administrator/rollback assumptions,
including what happens after rollback, lost state, key rotation and unresolved
original send. Keep fail-closed with recovery required; no silent fallback.
A promise to defend against local root/backup rollback would require a separately
qualified external trust/monotonic witness or independently controlled hardware.

## Concrete next implementation checklist

1. **Authority owner and custody (selection required).** Appoint administrator,
   machine/domain and signed software release. Implement actual durable owner
   state with globally unique scoped enrollment/role keys and history epoch,
   current release/seat admission, revocation and atomic issue/spend/history
   query/outcome; separately verify current origin, pins, clock, root ceremony,
   continuity and recovery. Do not promote disposable SQLite or test keys.
2. **Native installed gateway (C4b).** Reuse exact Identity host, protected
   packet/seat/process birth/release evidence and installed signed/SELinux
   boundary. Bind TLS certificate pins to the enrolled host/release/role and
   scope inside the protected service; TLS transport and caller-shaped objects
   alone are not trusted authority. Test body/recipient/source substitutions,
   expiry, logout, spoofed process, revoked seat, lost ACK, restart, power loss
   and rollback of each selected trust domain. No key logging/diagnostic secret
   output, no general command hook.
3. **C5 authenticated human review.** Actual protected reviewer displays exact
   current direct recipient, body, purpose, account/default handset route.
   Enroll/revoke distinct Social PHONE permission and per-send review. Native
   active-human approval must bind exact original commitment and signed
   current enrollment/history/lease; UI signatures or read preference are not
   approval. Scope Notifications separately; do not infer it from Social.
4. **Provider/effect integration.** Enroll the exact personal paired iPhone and
   actual signed BlueFerry release, current MAP route and native gateway.
   Stock BlueFerry Send is available to same-UID D-Bus clients; a separate
   system UID cannot simply assume access to that user's session bus. For
   enforced provider-wide protection, a reviewed provider-side authenticated
   gateway admission or constrained explicit connector is needed; never grant
   generic user-bus proxy access or label the stock native client as protected.
   If preserving the independent native client, clearly scope PA's guarantee
   to PA's protected route, not arbitrary same-user external calls.
   Reuse BlueFerryHostReplyPort: validate current provider owner/profile/
   direct recipient after exact durable reserve and before effect; serialize
   against revocation; lost acknowledgment remains UNKNOWN, never retry under
   new original. Custody spend does not assert provider acceptance/delivery.
5. **Recovery and UI.** Connect authenticated original query/results to actual
   installed authority with current exact peer/session. Support explicitly
   approved successor/root/generation recovery without erasing outstanding
   original fences. Then expose actual owner state in existing Console Settings
   > Connections > PHONE // BLUEFERRY > SOCIAL PHONE and Social Device
   permission section; replace hard false only with genuine verified authority.
   Preserve read permission and keep Notifications closed until independently
   enrolled with its native live-card binding.
6. **Acceptance and deployment.** Independent security review, private
   multi-process and selected-machine failure/rollback tests, signed package
   and explicit operator install, root pin verification, exact phone enrollment,
   then distinct first real test-send approval. No real message before these.
   Manual native BlueFerry sending remains separate in the meantime.

The deploy-neutral wire/source qualification is shared by either choice.
Until the operator selects an actual trust architecture, do not create a
production authority or install/grant credentials. The next meaningful
development after selection is the actual protected custodian process and
gateway deployment boundary, not additional fake positive fixtures.
