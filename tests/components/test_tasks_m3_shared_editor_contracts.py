#!/usr/bin/env python3
"""M3 TASKS is a second UI for the Hub checklist, not a second store."""

from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
MENU = (ROOT / "widgets/TasksW.qml").read_text(encoding="utf-8")
HUB = (ROOT / "widgets/ApolloHubW.qml").read_text(encoding="utf-8")
EDITOR = (ROOT / "widgets/hub/ApolloHubTodoMini.qml").read_text(encoding="utf-8")
STORE = (ROOT / "services/hub/ApolloHubTodoStore.qml").read_text(encoding="utf-8")
QMLDIR = (ROOT / "services/hub/qmldir").read_text(encoding="utf-8")

# Reuse one registered singleton and one editor implementation.
assert "import qs.services.hub" in MENU and 'import "hub"' in MENU
assert "import qs.services.hub" in HUB
assert "singleton ApolloHubTodoStore 1.0 ApolloHubTodoStore.qml" in QMLDIR
assert MENU.count("ApolloHubTodoMini {") == 1
assert "todoStore: ApolloHubTodoStore" in MENU
assert "todoSnapshot: ApolloHubTodoStore.snapshot" in MENU
assert "todoStore: ApolloHubTodoStore" in HUB
assert "todoSnapshot: ApolloHubTodoStore.snapshot" in HUB
assert "visible: root.menuOpen && !root.storageReviewNeeded && root.activeMode.id === \"tasks\"" in MENU
assert 'visible: root.activeMode.id !== "tasks"' in MENU

# The TASKS page alone opts into the standard scrollable checklist star.
# The editor is also used by ApolloHub; opt-in avoids changing the Hub tile.
assert 'taskScrollbarEnabled: true' in MENU
assert 'property bool taskScrollbarEnabled: false' in EDITOR
assert 'id: todoList' in EDITOR
assert 'boundsBehavior: Flickable.StopAtBounds' in EDITOR
assert EDITOR.count('NeonScrollBar {') == 1
assert 'id: taskListRail' in EDITOR
assert 'parent: todoMini' in EDITOR
assert 'flickable: todoMini.taskScrollbarEnabled ? todoList : null' in EDITOR
assert 'geometryMode: "viewport"' in EDITOR
assert 'accountForContentOrigin: true' in EDITOR
assert 'handleStyle: "star"' in EDITOR
assert 'starSceneGraphRenderer: todoMini.taskScrollbarEnabled' in EDITOR
assert 'handleColor: Colors.magenta' in EDITOR
assert 'railColor: Colors.cyan' in EDITOR

# The cyan track already showed up on Sway, but the task star Canvas did not.
# The standard component now exposes a TASKS-only Qt Quick Shape renderer,
# keeping its default Canvas for all pre-existing Git/Hospital consumers.
scrollbar = (ROOT / "components/NeonScrollBar.qml").read_text(encoding="utf-8")
assert "import QtQuick.Shapes" in scrollbar
assert "property bool starSceneGraphRenderer: false" in scrollbar
assert "visible: !root.starSceneGraphRenderer" in scrollbar
assert "visible: root.starSceneGraphRenderer" in scrollbar
assert "function starSvgPath(width, height)" in scrollbar
assert "PathSvg {" in scrollbar
assert "path: root.starSvgPath(starGraphic.width, starGraphic.height)" in scrollbar
assert "fillColor: root.effectiveHandleColor" in scrollbar
assert "strokeColor: root.effectiveHandleColor" in scrollbar
assert "sourceComponent:" in scrollbar
assert "root.starStyle" in scrollbar
assert '&& taskListRail.scrollable' in EDITOR
assert 'taskListRail.reservedExtent : 0' in EDITOR
assert 'taskScrollbarEnabled: true' not in HUB

# The standalone TASKS panel can receive window-local Escape in all
# five modes. Only the editor pages create text inputs, and closing still
# empties pointer/keyboard capture without a permanent exclusive lock.
assert 'root.menuOpen && !root.storageReviewNeeded && root.activeMode.id === "tasks"' in MENU
assert "WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None" in MENU
assert "focusable: root.menuOpen" in MENU
assert "Keys.onEscapePressed: function(event)" in MENU
assert "tasksFrame.forceActiveFocus();" in MENU
assert "Qt.WindowShortcut" not in MENU
assert "PromptTextEditor {" in EDITOR
assert "singleLine: true" in EDITOR
assert "readonly property Item entryInput: entryPrompt.editor" in EDITOR
assert "onEditingEscape: {" in EDITOR
prompt = (ROOT / "components/PromptTextEditor.qml").read_text(encoding="utf-8")
# Both prompt modes retain consume -> blur -> caller event semantics.
# The compact TextInput is the actual opt-in native owner, not a second
# handler embedded in the multiline wrapper (which would double dispatch).
compact = (ROOT / "components/PromptCompactInput.qml").read_text(encoding="utf-8")
handler = "Keys.onEscapePressed: function(event) {"
assert prompt.count(handler) == 1
multiline = prompt.split(handler, 1)[1].split("}", 1)[0]
assert multiline.index("event.accepted = true;") < multiline.index(
    "prompt.releaseInputFocus();") < multiline.index("prompt.editingEscape();")
assert 'readonly property Item editor: singleLine && compactLoader.item ? compactLoader.item : field' in prompt
assert "if (editor.activeFocus) editor.focus = false;" in prompt

# An unopted compact query does not consume Escape; Tasks opts in through
# PromptTextEditor and receives exactly one explicit native signal.
assert compact.count(handler) == 1
assert "property bool captureEscape: false" in compact
assert "signal escapeRequested()" in compact
native_escape = compact.split(handler, 1)[1].split("\n    }", 1)[0]
assert "if (!input.captureEscape)" in native_escape
assert native_escape.index("if (!input.captureEscape)") < native_escape.index(
    "event.accepted = false;") < native_escape.index("return;") < native_escape.index(
    "event.accepted = true;") < native_escape.index("input.escapeRequested();")
assert native_escape.count("input.escapeRequested();") == 1
loader = prompt.split("id: compactLoader", 1)[1].split("\n    Connections {", 1)[0]
assert "active: prompt.singleLine" in loader
assert 'source: active ? Qt.resolvedUrl("PromptCompactInput.qml") : ""' in loader
assert "item.captureEscape = true;" in loader
connection = prompt.split("target: compactLoader.item", 1)[1]
assert connection.count("function onEscapeRequested() {") == 1
relay = connection.split("function onEscapeRequested() {", 1)[1].split("}", 1)[0]
assert relay.index("prompt.releaseInputFocus();") < relay.index("prompt.editingEscape();")
assert relay.count("prompt.editingEscape();") == 1
# Escape is a two-step local focus transition: prompt blur, then panel close.
# Hub's shared editor retains its normal focus release; no close signal exists.
assert "signal entryEscapeReleased()" in EDITOR
assert "onEntryEscapeReleased: {" in MENU
assert "tasksFrame.forceActiveFocus();" in MENU
assert "closeOnEscape" not in EDITOR
assert "closeOnEscape" not in MENU
assert "closeRequested" not in EDITOR
assert "onEntryEscapeReleased:" not in HUB
escape = EDITOR.split("onEditingEscape: {", 1)[1].split(
    "\n                    }", 1)[0]
assert "if (todoMini.editingTitle)" in escape
assert "todoMini.cancelRename();" in escape
assert escape.index("todoMini.cancelRename();") < escape.index("todoMini.entryEscapeReleased();")
assert "entryInput.focus = false;" in escape
assert "todoMini.entryEscapeReleased();" in escape
assert "menuOpen" not in escape
assert "entryInput.text =" not in escape  # Keep typed, unsaved add draft.
assert escape.index("entryInput.focus = false;") < escape.index(
    "todoMini.entryEscapeReleased();")
handoff = MENU.split("onEntryEscapeReleased: {", 1)[1].split("}", 1)[0]
assert "if (root.menuOpen)" in handoff
assert "tasksFrame.forceActiveFocus();" in handoff
assert "root.menuOpen = false" not in handoff

assert "width: root.menuOpen ? root.frameWidth : 0" in MENU
assert "height: root.menuOpen ? root.frameHeight : 0" in MENU
# Header X closes through the shared CloseButton without coupling task drafts
# or the editor's separate two-step Escape focus handoff to this click.
assert "managed: true" in MENU
assert "CloseButton {" not in MENU
assert "onManagedCloseRequested: root.menuOpen = false" in MENU
assert "if (!tasksFrame.dismissMenus()) root.menuOpen = false;" in MENU
assert "onLeftClicked: root.menuOpen = false" not in MENU
assert "onVisibleChanged:" in EDITOR
assert "entryInput.focus = false;" in EDITOR

# The badge is not a fictional cloud connection; report the actual local
# file state and don't announce a pending atomic save as durable.
for phrase in ('"NO FEED"', '"LOCAL"', '"READING"', '"SAVING"',
               '"LOCKED"', '"UNSUP"'):
    assert phrase in MENU, phrase
assert "taskStoreState === \"saving\"" in MENU
assert "text: root.feedStatus" in MENU

# Each action stays in the existing guarded editor and asynchronous store.
for method in ("addTask(", "renameTask(", "setTaskDone(", "removeTask("):
    assert method in EDITOR, method
assert "todoStore.removeTask(task.id, true)" in EDITOR
assert 'confirmDeleteId === modelData.id' in EDITOR
# The task-row destructive control uses the canonical Burn artwork,
# with the guarded canonical same-icon two-click and owner receipt.
assert "onBurnCommitRequested:" in EDITOR and "finishPendingBurn(" in EDITOR
assert "BurnButton {" in EDITOR
assert 'label: todoEntry.awaitingDelete ? "NO" : "⊹\\u200A࣪✎˖"' in EDITOR
assert 'labelPixelSize: todoEntry.awaitingDelete ? 10 : 12' in EDITOR
assert 'contentPadding: todoEntry.awaitingDelete ? 8 : 4' in EDITOR
assert 'labelElide: todoEntry.awaitingDelete ? Text.ElideRight : Text.ElideNone' in EDITOR
assert 'labelFontSizeMode: Text.FixedSize' in EDITOR
assert 'labelItem.color: todoEntry.awaitingDelete ? pencilAction.foregroundColor : Colors.white' in EDITOR
assert 'text: pencilFullMetrics.text' in EDITOR
assert 'x: -pencilColorMask.x' in EDITOR
assert 'pencilEndMetrics.advanceWidth - pencilPrefixMetrics.advanceWidth' in EDITOR
assert 'labelItem.textFormat: Text.StyledText' not in EDITOR
# 44+40px -> 32+26px returns 26px to the title while the row stays 22px
# tall. The NO/YES confirmation remains legible in the smaller buttons.
assert 'width: Math.max(24, actions.width - 23 - 32 - 26' in EDITOR
assert 'width: 32' in EDITOR
assert 'width: 26' in EDITOR
assert 'height: parent.height' in EDITOR
assert "onBurnCommitRequested:" in EDITOR and "finishPendingBurn(" in EDITOR
assert "destructive: true" in (ROOT / "components/BurnButton.qml").read_text()
assert "accentColor: Colors.red" in (ROOT / "components/BurnButton.qml").read_text()
assert 'onBurnArmed:key=>todoMini.requestDelete(todoEntry.modelData)' in EDITOR
assert 'todoMini.confirmDelete(todoEntry.modelData,taskBurn,key,token)' in EDITOR
assert 'label: todoEntry.awaitingDelete ? "YES" : "DEL"' not in EDITOR
assert "onTodoSnapshotChanged:" in EDITOR
assert 'storeState === "saving"' in EDITOR
assert "onSaveFailed: function(error)" in STORE
assert "onSaved:" in STORE
assert "atomicWrites: true" in STORE
assert "watchChanges: false" in STORE
assert 'Quickshell.dataDir + "/apollo-hub-todo-v1.json"' in STORE

# No added persistence, process, timer, sync or network side effect.
for token in ("FileView {", "JsonAdapter {", "Process {", "Timer {",
              "HttpClient", "XmlHttpRequest", "Quickshell.execDetached("):
    assert token not in MENU, token
assert STORE.count("FileView {") == 1
print("TASKS M3 shared-store/editor source contracts: PASS")
