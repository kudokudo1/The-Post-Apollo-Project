"""Source checks for the disabled production selection and no legacy fallback."""
from pathlib import Path
import re
ROOT=Path(__file__).resolve().parents[2]
def read(path):return (ROOT/path).read_text()
store=read("services/hub/ApolloHubTodoStore.qml")
router=read("services/projects/TaskStorageRouteR3p4b.qml")
assert "readonly property bool sqliteSelectedR3p4b: false" in store
assert "readonly property var sqliteProviderR3p4b: null" in store
assert "readonly property var consumerStore: storageRoute.activeStore" in store
assert '? (sqliteStore || blockedStore) : (legacyStore || blockedStore)' in router
assert not re.search(r"\b(?:Process|FileView)\s*\{",router)
assert "TaskSharedNativeBridgeR3p4" not in store
assert "TaskOwnedProcessCandidateR3p3b" not in store
assert store.count("todoFile.setText(")==1
assert 'path: todo.sqliteSelectedR3p4b ? "" : todo.storagePath' in store
stage=store.split("function stage(result)",1)[1].split("function importNoteTasks(batch)",1)[0]
assert stage.index("todo.sqliteSelectedR3p4b === true")<stage.index("pendingDocument = result.document")
for callback in ("onLoadFailed: function(error) {","onSaved: {","onSaveFailed: function(error) {"):
    assert callback+"\n            if (todo.sqliteSelectedR3p4b) return;" in store
for path in ("widgets/TasksW.qml","widgets/ApolloHubW.qml"):
    src=read(path)
    lines=re.findall(r"^\s*todoStore:\s*ApolloHubTodoStore[^\n]*",src,re.M)
    assert lines and all(line.strip()=="todoStore: ApolloHubTodoStore.consumerStore" for line in lines),path
assert "folderPersistentHost: ApolloHubTodoStore.sqliteSelectedR3p4b" in read("widgets/TasksW.qml")
assert "readonly property bool admissionReady: false" in router
assert 'function reloadFromDisk(){return false}' in read("services/projects/TaskSharedNativeBridgeR3p4.qml")
print("R3P4B disabled singleton selection / no fallback: PASS")
