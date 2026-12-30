# Apollo NAS setup — Gravity / Universal Connections handoff

The operator's NAS PC is physically attached but software setup is not yet
confirmed. A PC being powered/cabled is not an authenticated NAS share,
storage custody receipt, or approved route. Current source has no mounted
Gravity network-storage owner and the Universal Connections broker catalog
has no Apollo NAS provider. Existing Notes hybrid replica plans use
pc-local and apollo-nas destinations; NAS readback is only a synthetic byte
fixture, never a connection. The PC-local chooser correctly refuses network
filesystem mounts. Notes remains the local canonical writer; NAS holds
append-only independent replicas, never becomes a second primary.

## First setup decision

Recommended first pilot: **SMB3 authenticated encrypted dedicated share**.
Samba/SMB supports Linux and future mixed clients, and SMB3 can enforce
share/session encryption. A dedicated backup dataset/directory and explicitly
scoped account/ACL are required; no guest access, home/root-wide access or
public internet exposure. Alternative for a Linux-only NAS with a real
Kerberos deployment: **NFSv4 with Kerberos privacy (krb5p)**. Do not default
to anonymous or host-IP-only NFS identity. Choose one first; multiprotocol
sharing adds unnecessary custody ambiguity until there is a real need.
These are setup choices, not a mandate to install either now.

Official references:
- [Samba smb.conf, protocol/encryption settings](https://www.samba.org/samba/docs/current/man-html/smb.conf.5)
- [TrueNAS SMB reference](https://www.truenas.com/docs/references/smb/)
- [TrueNAS NFSv4/Kerberos security options](https://www.truenas.com/docs/scale/26/shares/nfs/addingnfsshares/)

Operator information still required before actual setup:
1. NAS operating system (already installed or desired).
2. Which physical PC/device and non-secret hostname/label is intended.
3. Dedicated share/dataset name, storage location and whether it is empty
   or already contains data. Do not format/reuse another volume implicitly.
4. Selected protocol and authenticated scope, PC-local/NAS/both as intended.
No password, credential, live probe, host access or installation requested
by this planning stage.

## Minimal owner route handoff

- Gravity: future actual transport/storage mechanism, no independent
  credential authority. Identify exact supported NAS host/share and current
  authenticated session or approved mount; no arbitrary fallback from a
  network-looking path. The source currently lacks that adapter.
- Universal Connections/Sign-In: sole enrolled provider/session/route
  authority; keep authentication and secrets in their owned boundary,
  verify exact server/share scope, return explicit read-only availability
  and revocation status, never infer grant from physical connectivity.
- Notes: accepts only an admitted exact destination receipt from that owner,
  ties immutable generation and selected destination to existing hybrid
  plan, independently verifies remote committed artifact bytes/receipt.
  Source writes continue locally offline; unavailable NAS never blocks them.
- Separate protected C3e trust custodian remains its own operator decision.
  NAS backup storage is not an identity/signing trust root.

First real adapter milestone after operator chooses NAS: Connections-owned
read-only exact route observation (host/share identity, authenticated
session, scoped rights, current availability; no Notes content/request).
Only then separately review destination enrollment, replica upload and
independent readback using the existing generation receipts. No new trust
protocol, second owner or live credentials in this review.

## Developer-only setup policy

ConnectionsNasSetupReview validates a bounded prospective selection and
uses the actual existing ConnectionsBrokerPolicy.requirement/decision.
It accepts no endpoint string, path, credential, grant or live request
input. hostNamed and shareNamed only mean the operator has named them in
the plan, never that ownership/availability is verified. The status is
missing information, conflicting plan, owner adapter required, or owner
contract review required. Every real connect/enroll/read/write/credential
and offsite-verification flag remains false. Even a hypothetical future
broker allowed decision cannot be promoted by this policy. Existing
Notes hybrid destination slot names are tested for exact parity.

This is not wired as a production provider or transport; the existing
display remains accurately not enrolled. Test:
`node tests/connections/test_connections_nas_setup_review.cjs`.
No LAN scan, host contact, mount, install, enrollment, credentials or
actual Notes bytes accessed.
