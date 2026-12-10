# Knowledge integration // architecture and reconciliation

Status: proposed architecture, operator-authorized documentation; not a blanket implementation or access grant.
Audit baseline: Post Apollo `c065b7ef0aba84528be39fa7874d7ee9c372bfb7` (2026-12-10). Owner lane: Scribes / Local Knowledge Integration. Other source owners retain authority. See [TRACKER.md](TRACKER.md) for checkpoints.

## Mission

Make the existing canonical knowledge available locally to the user and eventually authorized Trees and Hospital workers, without repeatedly retrieving GitHub repositories, copying all documents into each assistant, creating competing authorities, or requiring continuous operator supervision. Preserve the distinction between viewing, retrieval, retention, learning, sharing and mutation. Local availability does not grant access or execution authority.

## Evidence and findings

| Source inspected | Finding | Consequence |
|---|---|---|
| [TasksW](../../widgets/TasksW.qml), [ApolloHubNotesMini](../../widgets/hub/ApolloHubNotesMini.qml), [Notes policy](../hub/ApolloHubNotesPolicy.js) | To-Do and Apollo Hub share Notes and To-Do stores. Notes owns drafts, revision-aware saving, search, graph, and gated attachments. | Reuse the presentation and owner contracts; no duplicate notebook. |
| [NoteInteractiveRead](../../widgets/hub/NoteInteractiveRead.qml) | Selectable inert markup, checklist projection, gated asset receipts, separate edit requests. Existing Notes excerpt limit is 65,536 UTF-16 units. | Share pure formatter, not whole editor; preserve complete knowledge source. K4b merged with separate knowledge display bound. |
| [Projector](../../widgets/ProjectorW.qml), [PrismHelpContent](../../widgets/PrismHelpContent.qml), [Soul reader](../../widgets/PrismSoulReader.qml), [SoulOrigins](../prism/SoulOrigins.js), [Atlas](../prism/PrismAtlas.js) | Projector hosts Prism; Syntagma, Atlas and Soul retain distinct purposes. Soul has subject/chapter reading memory and specialized exhibits. | Preserve artwork and creator voice; reuse mechanisms without flattening interfaces. |
| [Knowledge reader](../../widgets/PrismKnowledgeReader.qml), [snapshot](snapshot.py), [manifest](manifest.json) | Verified local projection, 19 Markdown documents and 18 SVGs, two reader instances own request lifecycle. | Centralize orchestration later; no automatic sync, no unapproved access. |
| [Tomograph](../../widgets/TomographW.qml), [catalog](../tomograph/ServiceCatalog.js), [observations](../tomograph/RuntimeObservation.js), [history](../tomograph/ActivityHistory.js), [shell](../../shell.qml) | Owner-reported scalar observations, bounded session history, explicit resource evidence. Notes/To-Do already observed; knowledge not registered in audited catalog. | Add owner-reported state, never content or arbitrary paths; unknown is not healthy. |
| [Trash++](../../modules/Trash.qml), [lifecycle action deck](../../components/TrashLifecycleActionDeck.qml), [record index](../../scripts/trash/record_index.py) | Cleanup hosted from Camera, archive metadata/copies, GIO file Trash, managed copies, protected Hospital Room inventory. Notes/To-Do metadata discovery only. | Reuse review requests and source-owned lifecycle; no generic deletion authority. |
| [Hospital lifecycle](../hospital/HospitalRoomLifecycleService.qml), [bin](../hospital/HospitalRoomBinService.qml) | Protected native issuer and source receipts required; Room Burn prohibited. | Preserve owner and permission boundaries; native installation not verified. |
| [Archive capture](../../scripts/trash/archive_v2_capture_cli.py), [combined Burn](../../scripts/trash/trash_all_cli.py) | Capture allowlisted demo/weather copies only; combined Burn non-atomic across eligible GIO and managed copies. | Do not claim all owners enrolled or atomic destruction. |

## Original Forest reconciliation

Historical design evidence: [Forest Language v0.13.35, Edit Chain 002](https://github.com/kudokudo1/The-Post-Apollo-Forest-Project/blob/main/raw-import/2026-09-22-transfer/Trees/FOREST-LANGUAGE-Edited-Candidate-0.13.35-Edit-Chain-002.md), inspected blob `5fcd899aff88db3fd8090b2e7c6e0645235b1816`, working draft dated 2026-08-04. The original design is evidence, not an assertion of current implementation or approval of every draft definition.

| Original sections (lines in inspected blob) | Requirement or correspondence |
|---|---|
| 57–86, 631–695, 1220–1280 | Spirit/Voice guidance, living Forest Map, Tree of file and Paths. Prism/Atlas are corresponding interfaces, not yet full Voice implementation. |
| 2553–2572 | Verified local Constitution and Principles copies; identify revision and integrity; copies never outrank canonical Roots. Syntagma is not automatically either document. |
| 3698–3785 | Canonical vocabulary, technical identifiers, user authority, governed Heart, Soil; no silently changing terms. |
| 4288–4385, 4702–4750, 5483–5510, 5510–5600, 5822–5889 | Solid Material versus internal information, provenance, Source Leaves, retention states and Active Foliage. Access need not produce a Leaf. |
| 6026–6158, 6401–6448 | Approved Notes as Sunlight; permission inactive by default; Moss resumes context without automatically learning preferences. Soul reading memory resembles Moss, not formal Moss implementation. |
| 7867–8015, 8076–8156, 8654–8677, 9142–9200 | Maple is peer Tree, data steward, knowledge/workflow/preference specialist; separate read/use/retain/learn/refine/modify/share permissions. Notes connector should preserve native structure, metadata and reversible patches. |
| 11974–12062 | Mycelium accesses protected references and owner capabilities locally without automatically copying or absorbing. No invented transport; coordinate with Forest/Connections owners. |
| 12366–12428, 12647–12775, 12810–13054, 13105–13185 | Water/Sap/Tar Sap are protection grades; Light Syrup/Syrup/Molasses are refined Fertilizer Fluids. Molasses is Maple-bound. Syrup Bucket/Tap manage review and feeding; automatic feeding/revival disabled by default. |
| 6262–6335, 6698–6720, 6845–6951, 7003–7047, 2454–2504 | Golden Fruit, Spoiling Fruit, Leaf Litter, Cedar-mediated reuse and Trusted Shed exception. Trash++ is a candidate lifecycle surface, not equivalent to Chipper or Forest Fire. Discarded Syrup must not delete original source; Maple Ignore and Never Reabsorb remain effective. |

## Target responsibilities (proposed)

Projector is the host; Prism explains; Syntagma presents rules; Atlas maps; Soul preserves authored meaning; Notes creates and organizes; the knowledge service retrieves and verifies; Tomograph observes; Trash++ presents lifecycle actions; Mycelium provides scoped local access; Maple refines approved information; Cedar protects; Forest maintains Tree continuity; Hospital governs engineering work. These are complementary responsibilities, not a transfer of ownership.

Canonical content remains with original repositories, authored Soul/Atlas sources, or the Notes store. Use stable source references, not silently duplicated editable documents. Keep source identity, revision, provenance, classification, retention and applicable owner capabilities distinct. Classification is not permission. A read-only snapshot is a projection; freshness is independent of integrity.

### Contract requirements before cross-system integration

- Reuse existing buttons, frames, scrollbars, Soul and Tesseract controls. Preserve specialized exhibits and Notes drafts.
- One inert formatter, full verified source access, explicit plain-source fallback; bounded rendering and on-demand retrieval. No raw HTML execution, implicit remote assets or unrestricted links.
- Shared service owns request lifecycle, cancellation, stale-response rejection and verification. No polling/spawn loop, startup preloading or unbounded caches.
- Document outlines and relationships preserve heading/source identity; asset references use explicit allowlists and integrity checks. Git blob hashes and Notes SHA-256 assets are different contracts.
- Mycelial access must be permission-scoped, revocable, auditable and owner-mediated. Read, retain, learn, derive, modify and share are distinct; deny by default for protected material. No remote-model exposure of Tar Sap/Molasses.
- Lifecycle requests carry owner/resource/revision, policy/retention and confirmation evidence. Protected sources and Sturdy Leaves cannot be silently deleted; recoverable material and permanent deletion remain distinct. A discarded derivative never deletes its source. Cedar screening and Trusted Shed rules must precede any permitted Leaf Litter reuse.
- Tomograph receives bounded safe state, not documents, protected paths or raw errors. Resource claims require measurement.
- Synchronization must distinguish pinned integrity, current revision and stale state; no automatic overwrite. Editing requires source owner, review, revision checks and recoverability.

## Open boundaries

Separate historical Core Design Doctrine and complete Forest plan still need reopening; live Forest/Mycelium, Hospital/Connections permission contracts, Favorites, Trash++ full archive and Notes production record backend need targeted audits before their respective milestones. No claim of installed protected issuer or live Hospital registration. Coordinate with concurrent owners before changes. Do not use the working draft as a runtime authorization source.

## Recovery

Start with [TRACKER.md](TRACKER.md), [snapshot README](README.md), current GitHub main and relevant Syntagma AGENTS/OPERATE rules. Recheck ownership, open PRs and latest checkpoint before implementation. Preserve accepted K3 behavior. Do not merge without operator authority.
