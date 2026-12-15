# K5a // Knowledge owner acquisition v0

Baseline 168d69502f5eb9f049f1828be5070c3399077a00. Scribes owns local knowledge acquisition; Connections owns admission, consent and disclosure. This internal Python interface is not an authentication boundary or an external API.

The existing snapshot.py remains the source reader. Trusted owner supplies manifest, selected snapshot root and a nonempty reviewed selection of at most 64 exact (document ID, Git revision, Git blob) triples. No caller-selected filesystem root or scope expansion is admitted by any external interface. acquire_catalog verifies every selected document before returning only identity/revision/blob. acquire_document verifies selected identity and exact bytes, returns only reviewed subset of id/revision/blob/body in canonical order. Missing, stale, duplicate, unselected, tampered or unsupported selections refuse. No writes, caches, service processes, grants or transport are introduced.

Connections catalog currently uses knowledge.list {}, knowledge.search {query}, knowledge.read {document}; these request shapes cannot convey authority. Keep them unchanged. Owner-reviewed identity and fields must be supplied independently by a trusted admission/release custodian. Search over reviewed subsets is the next bounded addition, not yet exposed by this interface. Existing Projector CLI is unchanged and not a protected egress path. Detached data must be revalidated before external release; pinned integrity does not establish upstream freshness. Same-UID hostile callers remain outside the trust boundary.

Owner response for #3681: ACCEPT owner-mediated exact acquisition in principle; REVISE read to bind reviewed revision/blob/fields independently of untrusted arguments; HOLD external release, identity, consent, revocation, spend and transport until verified. No live registration claimed.

Tests use disposable Git snapshots and cover 15 field subsets, identity mismatch, duplicate/empty scope, unauthorized fields, tampering and read-only behavior. Hosted CI pending. K5b lifecycle and K5c UI migration remain outstanding.
