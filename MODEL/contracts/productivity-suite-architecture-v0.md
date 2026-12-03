✦︎✦︎✦︎ Meta Apollo Logos //

# Productivity Suite // Architecture V0

> STATE // Operator-directed goals; proposed technical architecture · 2026-12-03
> OWNER // Post-Apollo desktop; existing subsystem owners retain their seams.
> SCOPE // Documentation only; no runtime, migration, access grant or staffing authorization.

## Direction

Build a local-first productivity workspace for personal and organizational work. Immediate priority: NOTES and TASKS as useful interactive workspaces shared by the operator and authorized AI collaborators. Capture text, images, SVGs, diagrams and actionable plans from conversations. External GitHub, phone, calendar and booking synchronization comes later. A future Post Apollo browser should simplify capture and access, not become a mandatory storage owner. Calculator development may proceed in parallel as a foundation for mathematical documents, spreadsheets and graphs; presentation capabilities are a longer-term direction.

## Shared mechanisms, not duplicate applications

```text
[NOTES / DOCUMENTS] ~~ [TASKS / PLANNER] ~~ [CALENDAR]
       ~ ~ ~» [TABLES / CALCULATOR] ~ ~ ~» [PRESENTATIONS]
                 ~ ~ ~» [shared capabilities]
[document editing] [mathematics] [graphics] [relationships]
[record identity] [attachments] [search] [revisions] [permissions]
```

These are logical capability families, not approved daemons, APIs, database schemas or a demand for a monolithic store. Keep domain ownership: a task, a note, an event and a spreadsheet are different records even when related. Views can share a source; links can relate different sources. Stable identity is not a title or pathname. Existing Hub and TASKS projections demonstrate reuse without additional writers.

## Technical candidates (unverified)

- Qt QTextDocument and QML TextEdit can support rich text, lists, tables and images; investigate native formatting bridge, round-trip fidelity, resource loading and Quickshell compatibility before selecting an editor. Markdown portability is important; richer formatting may require a complementary structured representation. Do not freeze a format now.
- Calculator: investigate CPU++ graph primitives and TimeW numerical processing for reuse, not automatic ownership transfer. Spreadsheet formulas additionally require cell identities, dependency evaluation, errors and cycle handling.
- Presentation canvas requires editable positioned objects, layers, persistence and playback; rendering an SVG alone is not an editable slide.
- Attachments: propose separate bounded assets with stable references, validation and explicit lifecycle; no arbitrary SVG scripts, remote resource loads or executable content by default.
- AI/browser/Forest clients should use a common scoped operation boundary, not independently rewrite live notebook files. Separate read, create, edit, attach, link and delete authority; review concurrent changes, report provenance and reject stale revisions. No live grants implied.

## Existing decisions and ownership

Preserve [TASKS M12l ADR](tasks-storage-ownership-adr-m12l.md): one serialized local task authority, external adapters, no default privileged broker, explicit same-UID threat limitation. AI and multi-user access may change the threat model and require separate review, not a silent waiver. Notes has its own current writer and candidate record adapter. Do not equate revision checks with full version history or simultaneous collaboration. Universal Connections/Silverblue retain protected access ownership; GitW owns remote GitHub service; Clock/Calendar, Forest and Hospital retain their respective domains.

## Companion records

- [Capability audit](../../EVIDENCE/productivity-suite-capability-audit-20261203.md)
- [Notes and Tasks interaction plan](productivity-suite-notes-tasks-interaction-v0.md)
- [Development roadmap](productivity-suite-roadmap-v0.md)

Operator approval is for documenting the direction, not implementing, merging or activating it.
