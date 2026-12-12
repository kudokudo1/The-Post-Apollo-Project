# AI Connections III.2 // deny-only catalog candidate

**State:** isolated implementation candidate; no production activation or authorization.
**Ownership:** Universal Connections admission remains with its existing owners; Knowledge/K5 and Notes remain original resource owners. External Hospital-compatible work, not a live Hospital enrollment.
**Evidence:** [Phase II pilot handoff](../../EVIDENCE/ai-connections-phase-ii-pilot-handoff-20261212.md), merged #3665.

The module [ai_capability_catalog.py](../../services/connections/ai_capability_catalog.py) is deliberately standalone. It has no runtime imports from the registry, broker, Notes, Knowledge, Identity, Forest or Tomograph. The sole public-facing decision shape is a uniform refusal; there is no real transport or external endpoint. Catalog and validation details are local developer/control-plane metadata, never externally discoverable tools.

| Logical capability | Prospective wire name | Candidate arguments |
|---|---|---|
| knowledge.list | knowledge_list | empty object |
| knowledge.search | knowledge_search | query: nonblank text, up to 120 UTF-16 units |
| knowledge.read | knowledge_read | document: owner-relative identifier, up to 240 UTF-16 units |
| notes.list | notes_list | empty object |
| notes.search | notes_search | query: nonblank text, up to 160 UTF-16 units |
| notes.read | notes_read | note: stable note ID, revision: positive integer |

All six entries are HOLD, enabled=false, read-only intent. The names identify proposed functions, not evidence of a connected client. Revision is required in this candidate Notes read request (unlike the combined synthetic II.6 read); this is not a frozen MCP schema. Owner revision semantics and identifier grammar require review. Knowledge identifiers are syntax checked, never resolved as filesystem paths. Shape-valid input is not a grant, and list/search remain subject to owner resource scope before enumeration.

## Candidate boundary

Untrusted JSON bytes, maximum 4096 bytes and eight nested JSON containers (counted outside strings before parsing), strict UTF-8, no duplicate keys or nonfinite constants, exact contract/capability/arguments fields. All caller-supplied identity, grant, session, purpose, audience, policy and scope overrides fail validation. No provider/model/session/connection is authenticated or inferred. A future authenticated host must supply admission separately and cannot rely on this fixture as an authorization engine.

Internal inspect_request returns only a shape classification, not caller text or identifiers. decide returns the same detached object for every input: contract pa.ai-capability.v0, allowed false, status REFUSED. No lookup, side effect, I/O, source inspection or dispatch is implemented. Python module import may read normal interpreter modules; no application data access is intended. No claim of hostile process isolation or timing-side-channel resistance.

No changes to ConnectionsRegistry.qml, ConnectionsBrokerPolicy.js, existing counters, protected services, QML imports, autostart, owner paths, storage, or live shell. No extra packages. No grants, credentials, real Notes content, pilot-specific IDs or control artifacts.

## Verification

Run from a disposable checkout with Python 3: python3 -I -B tests/components/test_ai_capability_catalog.py.
The dedicated workflow executes the offline suite. It covers detached catalog, all six syntactically valid requests still denied, exact schema and caller authority overrides, unknown effects, input bounds, duplicate/invalid frames, explicit nesting limits with quoted delimiter regression, and guarded application I/O. Tests do not contact clients, providers or the local notebook. CI and operator review are separate from production verification.

## Next

Owner compatibility review before shared seam changes. III.3 may present static candidate inventory and truthful HOLD status; never infer current client health from historical pilot success. Keep existing protected holds. III.4/5 require real enrollment, owner-mediated retrieval, verified audience, grant lifecycle and release/revocation semantics before any positive decision. Do not promote this candidate into a competing broker.
