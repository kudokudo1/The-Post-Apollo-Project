✦︎✦︎✦︎ Meta Apollo Logos //

# Productivity Suite // Capability audit · 2026-12-03

> STATE // Source observations and provisional comparative estimates; not native acceptance.
> OWNER // Post-Apollo desktop. Evidence from default-branch file reads and merged PR metadata during the architecture discussion; files were not originally read at one pinned commit. Blob identifiers below identify the inspected versions. Recheck current HEAD before development.

## Observed source

| Source (relative to repository root) | Observation | Inspected blob |
| --- | --- | --- |
| [Notes policy](../services/hub/ApolloHubNotesPolicy.js) | JSON notebook: 100 notes, 100 folders, 8 folder levels, 12 tags/note, 32 links/note, 65,536 UTF-16 units/body, 1,048,576 serialized units/notebook; bounded inert Markdown preview | 68b2e9ac30b57fcc9d296790be3c7aeb0405bdea |
| [Notes editor](../widgets/hub/ApolloHubNotesMini.qml) | Plain-text editing; separate rich-text preview; folders, search, tags, favorites, links, graph, import/export; injected store | 70c92ad101ba7008b444f0fc33322924cac7d868 |
| [Notes store](../services/hub/ApolloHubNotesStore.qml) | Shared local JSON path; revision-aware mutations, process-backed writer requesting prior hash check and readback | 8d8b8421d20111514f4c0f3607b8dcc70cee7e53 |
| [Record adapter](../services/hub/NotesRecordEditorAdapter.qml) | Candidate paginated/async interface; liveWriteReady false | 20fe07b7e7adac52ca4eb83fc8b6fb13c203d062 |
| [TASKS widget](../widgets/TasksW.qml) | TASKS/TODAY/PROJECTS/PLANNER/SYNC/NOTES share existing task and note stores | e386a404d52ccb8fa25b79e5771d2353a86811ec |
| [Task policy](../services/hub/ApolloHubTodoPolicy.js) | 200 tasks, 30 projects, 2,000-unit descriptions, date-only due dates | 42ba0369a5ce1e4d9a8aa984860c2e82a8460af7 |
| [Task store](../services/hub/ApolloHubTodoStore.qml) | Existing FileView writer; guarded writer and encrypted recovery gates false | 8f39f57c72315a769e4847e9d87e245a0c8b1856 |
| [SYNC pane](../widgets/tasks/TaskSyncConnectionsPane.qml) | Overview/map/review/history/recovery; GitW navigation and local preview, not attached remote identities | 14305f868088aa0ddb93319ccb6e57bd53357f73 |
| [Hub Calendar](../widgets/hub/ApolloHubCalendarMini.qml) | Civil-date calendar and local task projection; external events not connected | 4e2ce4b2418b8ab21765b72d676dab3f19b04ec3 |
| [Connections broker](../services/connections/ConnectionsBroker.qml) | Availability probe; credential actions disabled | f66b4d84a6f28cd940e902fea1e2b2830a6d2a49 |

Merged [Notes N1 #3294](https://github.com/kudokudo1/The-Post-Apollo-Project/pull/3294) established dedicated Notes and Markdown transfer; later source is richer. Merged [C5d #1562](https://github.com/kudokudo1/The-Post-Apollo-Project/pull/1562) provides CI-only synthetic signed reviewer evidence, not human consent. No claim of installed version, runtime performance or current Hospital ownership. Search returned empty results; exact assignment reconciliation incomplete.

## Mechanism comparison

Docs/Word: structured rich-text document operations, editing, formatting, embedded resources, layout, history and collaboration versus Notes' text body and inert preview. Qt already offers rich-text primitives, but a native feasibility test is needed. Sheets/Excel: cells store values or formulas, a dependency graph recalculates results; Calculator alone is not a spreadsheet. Slides/PowerPoint: ordered pages contain editable positioned elements and transformations; existing QML/SVG rendering is only a supporting primitive.

References for further feasibility review: [Qt QTextDocument](https://doc.qt.io/qt-6/qtextdocument.html), [QML TextEdit](https://doc.qt.io/qt-6/qml-qtquick-textedit.html), [Docs document structure](https://developers.google.com/workspace/docs/api/concepts/structure), [Sheets CellData](https://developers.google.com/workspace/sheets/api/reference/rest/v4/spreadsheets/cells), [Slides page elements](https://developers.google.com/workspace/slides/api/reference/rest/v1/presentations.pages).

## Conversation estimates (heuristic only)

Approximate readiness toward a practical operator workflow, not measured completion, feature parity, cost, schedule or certification. No formal rubric or native testing supports these percentages; retain as discussion history, not acceptance targets.

| Application family | Illustrative estimate | Principal remaining work |
| --- | ---: | --- |
| Keep / Sticky Notes | 85% | interaction polish |
| Microsoft To Do / Google Tasks | 65% | hierarchy, progress, sync |
| Obsidian | 45% | rich editing, assets, interoperability |
| OneNote | 40% | multimedia and flexible editing |
| Docs / Word | 30% | document editor and layout |
| Calendar / Outlook Calendar | 30% | events, time zones, sync |
| Trello / GitHub Projects | 25% | boards and workflows |
| Notion | 25% | interactive blocks and collaboration |
| Drive / OneDrive | 15% | file access, sharing and sync |
| Sheets / Excel | 10% | spreadsheet engine not verified |
| Slides / PowerPoint | 10% | editable canvas not verified |

These estimates overlap heavily. Shared infrastructure advances multiple families; do not sum them. Calculator/graphics reuse, Qt native editing, record migration and live behavior require separate evidence.
