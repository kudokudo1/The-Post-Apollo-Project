# C10 // Local Identity and Connections readback receipts

Only the existing local layout identities, account display labels, organization
directory/structure/portfolio and local relationship records are admitted.
Each existing reader starts its own exact repeat ticket only after accepting
a refresh; the same validated reader terminal settles it. Startup reads and
writer acknowledgements never settle a repeat. One-response reads expose
unknown progress.

The existing Connections Social status reload and Identity local seven-store
refresh (and four relationship stores when individually shown) retain their
original caller-owned admission. The shared local receipt batch captures the
exact source objects and individual admitted generations; on replacement or
supersession it cancels instead of accepting another owner's terminal. Its
only measured progress is the actual number of original owner readbacks
settled divided by the requested roster. Partial or failed admission cannot
succeed. No new Process/reader/request, automatic retry or timer is introduced.

Universal Sign-In/verified identity and host/account recheck, Phone readiness,
provider session recheck, grants, credentials, connection authorization, and
payment or protected writes are separate mechanisms. The #6526–6528 C10
rollout explicitly excluded them. Favorites has no added C10 refresh in that
rollout: existing local favorites/source inventory is independent of an
explicit repeat. No fabricated loading receipt or extra operation is added.

Private native witness tests/messaging/run_social_local_readback_private.sh
uses the mounted actual seven-store control and real private local helpers,
actual Connections two-reader owner, exact progress, duplicate refusal,
malformed source failure and source replacement cancellation. Empty synthetic
XDG and no provider access/network.
