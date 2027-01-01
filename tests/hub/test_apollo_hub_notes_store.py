#!/usr/bin/env python3
"""B8 Notes backend: isolated single-writer, revision checks, no autosave."""
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
store=(ROOT/"services/hub/ApolloHubNotesStore.qml").read_text()
policy=(ROOT/"services/hub/ApolloHubNotesPolicy.js").read_text()
qmdir=(ROOT/"services/hub/qmldir").read_text()
layout=(ROOT/"services/hub/ApolloHubLayout.js").read_text()
shell=(ROOT/"shell.qml").read_text()
todo=(ROOT/"services/hub/ApolloHubTodoStore.qml").read_text()
workflow=(ROOT/".github/workflows/apollo-hub-notes.yml").read_text()

for needle in (
    "pragma Singleton", "import Quickshell.Io",
    'import "ApolloHubNotesPolicy.js" as NotesPolicy',
    'Quickshell.dataDir + "/apollo-hub-notes-v1.json"',
    'property string storageState: "unchecked"',
    "function requestConsumerRefresh()", "function flushConsumerRefresh()",
    "property var document: NotesPolicy.emptyDocument()",
    "property var pendingDocument: null",
    "readonly property var snapshot:",
    "NotesPolicy.displayList(storageState,document,errorCode)",
    "function getNote(id)", "function acceptLoaded(raw)",
    "function reloadFromDisk()", "function stage(result)",
    "function createNote(title, body)",
    "function saveNote(id, expectedRevision, title, body)",
    "function deleteNote(id, expectedRevision, confirmed)",
    "NotesPolicy.update(", "NotesPolicy.remove(",
    'storageState="saving"', 'authority.request("save",sourceHash,raw)',
    'authority.request("load",null,null)', "NotesJsonWriterBridge {",
    "notes.sourceHash=data.sourceHash", "NotesPolicy.serialize(result.document)",
):
    assert needle in store, "Missing Notes persistence contract: "+needle

assert "Component.onCompleted: reloadFromDisk()" not in store
assert "loadNotebookWhenVisible: true" in (ROOT/"widgets/TasksW.qml").read_text()
assert "loadNotebookWhenVisible: true" in (ROOT/"widgets/hub/ApolloHubTile.qml").read_text()
assert "onNotesDemandChanged: refreshNotesOnEntry()" in (ROOT/"widgets/cpuplus/CpuPlusSettingsAiPermissionPreview.qml").read_text()

for needle in (
    ".pragma library", "function validate(", "function parse(",
    "function create(", "function update(", "function remove(",
    "function displayList(", "function detail(",
    "MAX_NOTES = 100", "MAX_TITLE_LENGTH = 120",
    "MAX_BODY_LENGTH = 65536", '"UNSUPPORTED_VERSION"',
    '"INVALID_JSON"', '"DUPLICATE_ID"', '"SEQUENCE_REWIND"',
    '"STALE_REVISION"', '"CONFIRM_REQUIRED"',
    "current.revision+1", "updatedAtMs:",
):
    assert needle in policy, "Missing Notes model contract: "+needle

assert "singleton ApolloHubNotesStore 1.0 ApolloHubNotesStore.qml" in qmdir
# TM6b (#3415) explicitly observes two scalar properties from the
# existing singleton. Permit those exact bindings, not arbitrary access.
notes_observation_bindings = {
    "notesStorage: ApolloHubNotesStore.storageState",
    "notesAttachmentBusy: ApolloHubNotesStore.attachmentBusy",
}
notes_shell_lines = [line.strip() for line in shell.splitlines() if "ApolloHubNotesStore" in line]
assert len(notes_shell_lines)==len(notes_observation_bindings)
assert set(notes_shell_lines)==notes_observation_bindings
tomograph_shell = shell.split("    TomographW {",1)[1].split("    // Projector remains",1)[0]
assert all(binding in tomograph_shell for binding in notes_observation_bindings)
tomograph=(ROOT/"widgets/TomographW.qml").read_text()
assert "property var notesStorage: null" in tomograph
assert "property var notesAttachmentBusy: null" in tomograph
assert "ApolloHubNotesStore" not in tomograph
# The observer has no document access and introduces no second writer.
# Singleton initialization timing is a separate runtime qualification.
assert "ApolloHubNotesStore" not in todo
assert "apollo-hub-notes-v1.json" not in todo
assert 'apollo-hub-todo-v1.json' not in store
assert "ApolloHubNotesStore" not in layout
assert 'module: "notes"' in layout
assert "FileView {" not in store and "notesFile.setText(" not in store
assert store.count("NotesJsonWriterBridge {")==1
assert store.count('authority.request("save",sourceHash,raw)')==1
bridge=(ROOT/"services/hub/NotesJsonWriterBridge.qml").read_text()
assert bridge.count("Process {")==1 and "if (!busy || !exited || !streamed) return;" in bridge
assert "scripts/notes/json_writer_authority.py" in bridge
assert "worker.write(gate.frame)" in bridge
assert "onAdapterUpdated:" not in store
assert "onFileChanged:" not in store

for forbidden in (
    "Process {", "Timer {", "Quickshell.execDetached(", "SystemTelemetry {",
    "Connections {", "onTextChanged:", "writeAdapter(",
    "Qt.openUrlExternally(", ".execute(", ".launch(",
):
    assert forbidden not in store+policy, "Notes unexpectedly runs actions: "+forbidden

for needle in (
    '"services/hub/ApolloHubNotesPolicy.js"',
    '"services/hub/ApolloHubNotesStore.qml"',
    '"services/hub/qmldir"',
    '"tests/hub/test_apollo_hub_notes_policy.cjs"',
    '"tests/hub/test_apollo_hub_notes_store.py"',
    'node tests/hub/test_apollo_hub_notes_policy.cjs',
    'python3 tests/hub/test_apollo_hub_notes_store.py',
):
    assert needle in workflow, "Missing CI registration: "+needle
print("ApolloHub B8 local Notes singleton and no-autosave source contracts passed")

menu=(ROOT/"widgets/TasksW.qml").read_text()
editor=(ROOT/"widgets/hub/ApolloHubNotesMini.qml").read_text()
assert menu.count("ApolloHubNotesMini {")==1
assert 'visible: root.menuOpen && root.activeMode.id === "notes"' in menu
assert "notesStore: ApolloHubNotesStore" in menu
assert "notesSnapshot: ApolloHubNotesStore.snapshot" in menu
assert "EnergyProgressFace {" in menu and 'progressMode: "indeterminate"' in menu
assert "notesStore.maxBodyLength" in editor
assert "SAVE REJECTED // " in editor and "NOT CONFIRMED" in editor
assert "FileView {" not in menu+editor

assert "fullNotebookMode: true" in menu
assert "function searchNotes(query)" in store
assert "NotesPolicy.search(storageState,document,query)" in store
assert "NotesPolicy.markdownPreview(bodyInput.text)" in editor
assert "readOnly: true" in editor and "bodyInput.copy()" in editor
assert "Qt.openUrlExternally" not in editor and "onLinkActivated" not in editor

assert "function createFolder(parentId, name)" in store
assert "function moveNote(id, revision, folderId)" in store
assert "function createNoteInFolder(title, body, folderId)" in store
assert "NotesPolicy.folderRows" in editor and "NotesPolicy.folderPath" in editor
assert "notesStore.deleteFolder(folder.id,folderDeleteRevision,true)" in editor
assert "notesStore.moveNote(openedId,openedRevision,id || null)" in editor
assert "fileContextHidden" in editor

assert "folderDeleteRevision !== currentFolder.revision" in editor
assert "folderDeleteArmed = false" in editor

assert "function saveNoteMetadata(id, revision, tags, favorite)" in store
assert "NotesPolicy.setNoteMetadata(document,id,revision,tags,favorite,Date.now())" in store
assert "notesStore.saveNoteMetadata(openedId,openedRevision,draftTags,draftFavorite)" in editor
assert "notesStore.searchFavorites(searchInput.text)" in editor
assert "metadataOpen &&" in editor

assert "function saveNoteLinks(id, revision, links)" in store
assert "NotesPolicy.setNoteLinks(document,id,revision,links,Date.now())" in store
assert "notesStore.saveNoteLinks(openedId,openedRevision,next)" in editor
assert "NotesPolicy.relationshipRows(entries,openedId" in editor
assert "openRelatedNote(modelData.id)" in editor
assert "UNLINK_NOTE_FIRST" in policy

graph=(ROOT/"widgets/hub/NoteKnowledgeGraph.qml").read_text()
assert 'label: notesMini.graphOpen ? "LIST" : "GRAPH"' in editor
assert "active: notesMini.fullNotebookMode && notesMini.visible && !notesMini.editorOpen && notesMini.graphOpen" in editor
assert "notes: notesMini.entries" in editor
assert "notesMini.openNote({id:id})" in editor
assert "GraphPolicy.project(notes)" in graph
assert "GraphPolicy.starVertices" in graph
assert "signal openRequested(string id)" in graph
for forbidden in ("FileView {","Process {","Timer {","Animation {","saveNote","deleteNote","notesStore","Qt.openUrlExternally"):
    assert forbidden not in graph, "Graph must remain a bounded read-only projection: "+forbidden

# The legacy graph remains strict, and the paged mode labels a partial projection.
assert "partialGraph: notesMini.pagedNotebook" in editor
assert "notesMini.catalogMatches" in editor
assert "GraphPolicy.project(notes,true)" in graph
assert "PAGE ONLY" in graph

# Operator-approved action semantics: preserve cyan for contextual surfaces,
# not as the automatic identity for creation/renewal or intermediate edits.
import re
for label in ("NEW","SAVE","RELOAD","REFRESH","+ FOLDER","CREATE TASKS","INSERT IMAGE","SAVE TAGS / FAVORITE"):
    assert re.search(r'label: "'+re.escape(label)+r'";\s*accentColor: Colors\.green',editor),label
for label in ("RENAME","RECOVERY"):
    assert re.search(r'label: "'+label+r'";\s*accentColor: Colors\.yellow',editor),label
assert "Flow {\n            id: listHeader" in editor
header=editor.split("id: listHeader",1)[1].split("id: searchFrame",1)[0]
assert "height: implicitHeight" in header and "height: listHeader.controlHeight" in header
assert "labelPixelSize: notesMini.fullNotebookMode ? 12" in header
assert 'ChecklistPolicy.project(bodyInput.text).length>0' in editor
# The local Tasks editor and task details use the same established palette.
todo=(ROOT/"widgets/hub/ApolloHubTodoMini.qml").read_text()
details=(ROOT/"widgets/tasks/TaskDetailsPane.qml").read_text()
assert 'label: "RELOAD"; accentColor: Colors.yellow' in todo
assert 'label: todoMini.editingTitle ? "SAVE" : "ADD"\n                accentColor: Colors.green' in todo
assert 'label: "SAVE"; accentColor: Colors.green' in details
print("Productivity action color roles and wrapping header source contracts PASS")

# Explicit operator refinements supersede the generic action family.
assert 'label: "IMPORT"; accentColor: Colors.blue' in editor
assert 'accentColor: modelData.action === "bold" ? Colors.blue : Colors.yellow' in editor
for label in ('label: notesMini.graphOpen ? "LIST" : "GRAPH"',
              'label: notesMini.favoritesOnly ? "★ FAVORITES // ON" : "☆ FAVORITES // OFF"',
              'label: notesMini.draftFavorite ? "★ FAVORITE" : "☆ NOT FAVORITE"'):
    assert re.search(re.escape(label)+r'\s+accentColor: Colors\.magenta',editor),label

# Specific editor action identities, independent of the list header.
assert 'label: "UNDO"; accentColor: Colors.red' in editor
assert 'label: "REDO"; accentColor: Colors.green' in editor
assert 'label: "EXPORT MD"; accentColor: Colors.blue' in editor
assert 'label: notesMini.previewMode ? "SOURCE" : "READ"\n                accentColor: Colors.magenta' in editor
back=editor.split("id: backButton",1)[1].split("id: documentActions",1)[0]
assert 'BackDaggerButton {\n                id: backButton' in editor
assert 'backCaption: notesMini.discardArmed ? "DISCARD" : ""' in back
assert 'onBackRequested: notesMini.exitEditor()' in back
back_component=(ROOT/"components/BackDaggerButton.qml").read_text()
cross_component=(ROOT/"components/CrossCloseButton.qml").read_text()
assert "CrossCloseButton {" in back_component and "onCloseRequested: backRequested()" in back_component
assert "accentColor: Colors.red" in cross_component and "redDismissPress: true" in cross_component
reload=editor.split("id: reloadButton",1)[1].split("id: cancelDeleteButton",1)[0]
assert 'label: "RELOAD"; accentColor: Colors.yellow' in reload
# Stop before the sibling empty-list message, not inside its component.
row=editor.split("id: noteRow",1)[1].split("\n        NotesGlowText {\n            anchors.centerIn: noteList",1)[0]
assert "hoverFillColor: Colors.yellow" in row
assert "color: noteRow.hovered ? Colors.orange : Colors.magenta" in row
assert row.count("height: 1; color: Colors.cyan")==1
assert "anchors.bottom: parent.bottom" in row
assert "anchors.top: parent.top" not in row
assert row.count("textFormat: Text.StyledText")==2
assert "color: Colors.orange" in row
assert row.count("notesMini.noteRowMarkup(")==2
assert '.replace(/&/g,"&amp;").replace(/</g,"&lt;").replace(/>/g,"&gt;")' in editor
print("Notes row identity, punctuation escaping, dividers and editor colors PASS")

# Notes-specific glow: sample the glyph, never the whole row or its hover fill.
assert "component NotesGlowText: Item" in editor
assert "safeSource: glowText.visible && glyph.text.length > 0 ? glyph : null" in editor
assert "foregroundColor: glyph.color" in editor
assert "component NotesGlowAction: ActionButton" in editor
assert "contentGlowRadius: VisualLanguage.textHashRadius" in editor
assert "contentGlowSamples: VisualLanguage.textHashSamples" in editor
assert "contentGlowIdleOpacity: VisualLanguage.textHashOpacity" in editor
assert editor.count("softGlowEnabled: false")==1
assert "contentGlowEnabled: false" in row
assert "HaloGlow {" in row
assert row.count("NotesGlowText {")==2
for source in ("bodyInput","renderedText"):
    assert f"{source}.width <= 1024 && {source}.height <= 512" in editor
    assert f"{source}.text.length > 0 ? {source} : null" in editor
for name in ("NoteInteractiveRead","NoteKnowledgeGraph","NoteAttachmentRecoveryPanel","NoteAttachmentActivationPanel"):
    surface=(ROOT/"widgets/hub"/(name+".qml")).read_text()
    assert "layer.effect: MultiEffect" in surface
    assert "shadowHorizontalOffset: 0" in surface
    assert "shadowVerticalOffset: 0" in surface
    assert "shadowOpacity: 0.84" in surface
    assert "width <= 1024" in surface
print("Notes bounded text and halo glow source contracts PASS")

# Allow optical spill horizontally while retaining the vertical scroll clip.
notes_list=editor.split("id: noteList",1)[1].split("anchors.centerIn: noteList",1)[0]
assert "readonly property int rowGlowGutter: 12" in editor
assert "leftMargin: -notesMini.rowGlowGutter" in notes_list
assert "rightMargin: -notesMini.rowGlowGutter" in notes_list
assert "clip: true" in notes_list
assert "id: noteDelegate" in notes_list
assert "x: notesMini.rowGlowGutter" in row
assert "width: Math.max(0, parent.width - 2 * notesMini.rowGlowGutter)" in row
assert "baseOpacity: 0.15" in row and "spread: 1" in row
assert "readonly property int taskGlowGutter: taskScrollbarEnabled ? 12 : 0" in todo
assert "rightInset: edgeInset + todoMini.taskGlowGutter" in todo
assert "anchors.leftMargin: todoMini.taskGlowGutter" in todo
assert "id: pencilColorMask" in todo
assert "text: pencilFullMetrics.text" in todo
assert "labelItem.color: todoEntry.awaitingDelete ? pencilAction.foregroundColor : Colors.white" in todo
assert "handleColor: Colors.magenta" in todo
print("Notes horizontal glow clearance, subtle divider and Tasks star color contracts PASS")

# Operator semantic overrides and the existing AppControl cursor recipe.
assert re.search(r'label: notesMini.openedFavorite[^\n]+\n\s+accentColor: Colors\.magenta',editor)
assert re.search(r'OpenButton\s*\{[^{}]*label: "OPEN TASKS"',editor)
compact=(ROOT/"components/PromptCompactInput.qml").read_text()
for name in ("searchInput","linkSearchInput"):
    assert f"AnimatedTextCursor {{ input: {name} }}" in editor
    query=editor.split(f"id: {name}",1)[1].split("AnimatedTextCursor",1)[0]
    assert "rejectLineSeparators: false" in query
    assert "selectionColor: Colors.yellow" in query
assert "ApolloTextInput {" in compact
assert "cursorDelegate: useNativeCaret ? null : externalWritingCaret ? hiddenCursor : writingCursor" in (ROOT/"components/ApolloTextInput.qml").read_text()
assert "Item { width: 0; height: 0; visible: false; opacity: 0 }" in (ROOT/"components/ApolloTextInput.qml").read_text()
assert "validator: rejectLineSeparators ? strictLineValidator : null" in compact
# TASKS entry now uses the exact same native cursor through the compact
# shared prompt, without a redundant sibling cursor.
assert "readonly property Item entryInput: entryPrompt.editor" in todo
assert "singleLine: true" in todo and "selectionColor: Colors.yellow" in todo
assert "AnimatedTextCursor { input: entryInput }" not in todo
prompt=(ROOT/"components/PromptTextEditor.qml").read_text()
assert 'item.writingCaretObjectName="compactPromptCaret"' in prompt
assert "input: compactLoader.item" not in prompt
assert "cursorDelegate: Item { width: 0; height: 0; visible: false }" in prompt
for filename, actions in (
    ("TaskProjectsPane.qml",("ADD","OPEN")),
    ("TaskPlannerPane.qml",("OPEN",)),
    ("TaskPlannerSchedulePane.qml",("ADD",)),
    ("TaskTodayPane.qml",("OPEN",)),
    ("TaskSyncConnectionsPane.qml",("OPEN GITHUB PROJECTS",)),
):
    pane=(ROOT/"widgets/tasks"/filename).read_text()
    for action in actions:
        if action.startswith("OPEN"):
            assert re.search(r'OpenButton\s*\{[^{}]*label: "'+re.escape(action)+r'"',pane),(filename,action)
            assert "accentColor: Colors.orange" in (ROOT/"components/OpenButton.qml").read_text()
        else:
            assert re.search(r'label: "'+re.escape(action)+r'"[^\n]*\n\s+accentColor: Colors\.green',pane),(filename,action)
planner=(ROOT/"widgets/tasks/TaskPlannerPane.qml").read_text()
for arrow in ("‹","›"):
    assert re.search(r'label: "'+arrow+r'"[^\n]*\n\s+accentColor: Colors\.yellow',planner)
print("Productivity prompt and semantic action overrides PASS")

# TASKS uses the same sampled glyph recipe as Notes. White remains white;
# the canonical component resolves the optical color to cyan.
task_glow=(ROOT/"widgets/tasks/TaskGlowText.qml").read_text()
hash_recipe=(ROOT/"components/TextHashGlow.qml").read_text()
assert "foregroundColor === Colors.white ? Colors.cyan" in hash_recipe
assert "foregroundColor: glyph.color" in task_glow
assert "safeSource: root.visible" in task_glow
assert "root.width <= 1024 && root.height <= 512" in task_glow
assert "implicitWidth: glyph.implicitWidth" in task_glow
assert "implicitHeight: glyph.implicitHeight" in task_glow
assert "TextHashGlow {" in task_glow
assert "TaskGlowText {" in todo
for filename, list_ids in (
    ("TaskProjectsPane.qml",("projectList","taskList")),
    ("TaskTodayPane.qml",("dueList",)),
    ("TaskPlannerPane.qml",("agendaList",)),
    ("TaskPlannerSchedulePane.qml",("taskList",)),
    ("TaskSyncPreviewPane.qml",("localInventory",)),
):
    pane=(ROOT/"widgets/tasks"/filename).read_text()
    expected_glow = "TaskSelectableGlowText {" if filename == "TaskTodayPane.qml" else "TaskGlowText {"
    assert expected_glow in pane
    assert pane.count("anchors.leftMargin: -12")==len(list_ids)
    assert pane.count("anchors.rightMargin: -12")==len(list_ids)
    for list_id in list_ids:
        assert "id: "+list_id+"GlowSlot" in pane
        # Migrated task lists preserve the 24px optical clearance and
        # additionally reserve actual shared scrollbar width.
        if filename=="TaskSyncPreviewPane.qml":
            assert "width: Math.max(0, "+list_id+".width - 24 - syncRail.reservedExtent)" in pane
            assert re.search(r"id:\s*syncRail",pane)
        else:
            assert "width: Math.max(0, "+list_id+".width - 24 - "+list_id+"Rail.reservedExtent)" in pane
            assert "id: "+list_id+"Rail" in pane
    assert pane.count("clip: true")>=len(list_ids)
print("Tasks canonical hash glow and horizontal list clearance PASS")
