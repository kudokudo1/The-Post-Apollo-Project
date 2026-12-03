✦︎✦︎✦︎ Meta Apollo Logos //

# Productivity Suite // Development roadmap V0

> STATE // Proposed sequence reflecting operator priorities · 2026-12-03
> ASSIGNMENT // Planning documentation only; not live Hospital staffing or implementation authorization.

## Priority lanes

| Lane | Work and dependencies | Exit evidence |
| --- | --- | --- |
| R0 | Reconcile current Notes/TASKS storage owners, record adapter, active PRs and exact HEAD; inspect Qt editor and attachment options | pinned audit, ownership map, native synthetic feasibility results |
| R1 | Notes UX: nested folders, quick tags, search, keyboard, customization, preserve draft lifecycle | operator native workflow acceptance |
| R2 | Rich documents: rendered checklist editing, formatting, safe images/SVG, attachment lifecycle; coordinate scalable storage | round-trip, malformed input, offline reopen, migration/rollback rehearsal |
| R3 | TASKS nested buckets, subtasks, derived progress | hierarchy invariants, no cycles/double count, persistence and native acceptance |
| R4 | Checklist import and linked reports | preview, explicit admission, stable IDs, duplicate/conflict and recovery tests |
| R5 | Authorized AI workspace operations; interface/security design starts alongside R0/R1, activation gated | scoped read/create/edit/link/attach, revocation, stale edit, deletion refusal, independently reviewed native security |
| R6 | Browser capture adapter and Forest integration, not a second writer | explicit selection and transfer, correct account/scope, no automatic exfiltration |
| C1 (parallel) | Calculator research: inspect CPU++ graph and TimeW calculation mechanisms; evaluate expression parser and safe deterministic evaluation | reusable engine feasibility and math/error tests |
| C2 | Tables/spreadsheet engine with formulas and dependency graph, after C1 and document model decisions | cell reference/cycle/error/recalculation tests, export fidelity |
| C3 | Editable presentations/canvas and playback | object editing, persistence, rendering, export and native playback |
| Later | External GitHub, calendar/Calendly, phone/NAS, Obsidian and company synchronization | owner-specific adapters, identity mapping, conflict handling, consent and offline behavior |

Lanes can overlap when ownership and data contracts permit. Do not block initial UX improvements on every long-term security or office-suite feature. Do not activate independent writer access just to speed up development.

## Gates and recovery

- Existing local Notes and TASKS data must remain readable. New storage/format migration needs backup, rehearsal, validated readback and rollback; no production migration approved here.
- Follow [M12l storage ADR](tasks-storage-ownership-adr-m12l.md); candidate privileged boundary requires evidence and separate authorization. Distinguish local integrity from hostile-process security.
- Browser, Universal Connections, Silverblue, Forest, GitW, Calendar/Clock, Hospital and existing Notes/TASKS owners coordinate at shared seams. No staff reassignment or new Room registration asserted.
- AI shared editing is a priority, not a late extra. Initial access may be narrow read/proposal/review paths; real writes require trusted authority and verified conflict handling. Browser integration is optional for core access.
- Each implementation step requires relevant tests, native acceptance where appropriate, and operator final review. No dates or staffing assumed.
- Keep [capability audit](../../EVIDENCE/productivity-suite-capability-audit-20261203.md) as historical evidence; update estimates only with explicit scope and verification.

## Current checkpoint

Documentation approved for preservation on 2026-12-03. Source audit found existing folders/tags/links, local task views, Notes candidate record adapter, disabled protected gates and local-only Git mapping. Next justified action is R0 ownership/source and native Qt feasibility review, not production activation. [Architecture](productivity-suite-architecture-v0.md) · [Interaction plan](productivity-suite-notes-tasks-interaction-v0.md).
