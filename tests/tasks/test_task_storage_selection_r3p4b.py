"""Source checks for one-shot production selection and no legacy fallback."""
from pathlib import Path
import re
ROOT=Path(__file__).resolve().parents[2]
def read(path):return (ROOT/path).read_text()
store=read("services/hub/ApolloHubTodoStore.qml")
router=read("services/projects/TaskStorageRouteR3p4b.qml")
assert "readonly property bool sqliteSelectedR3p4b: startupGate.productionSelected" in store
assert "readonly property bool legacyAllowedR3p7: startupGate.legacyAllowed" in store
assert "legacyStore: todo.legacyAllowedR3p7 ? todo : null" in store
assert "readonly property var sqliteProviderR3p4b: sqliteSelectedR3p4b ? productionProvider : null" in store
assert "readonly property var consumerStore: storageRoute.activeStore" in store
assert '? (sqliteStore || blockedStore) : (legacyStore || blockedStore)' in router
assert not re.search(r"\b(?:Process|FileView)\s*\{",router)
assert store.count("Projects.TaskSharedNativeBridgeR3p4 {")==1
assert store.count("Projects.TaskProductionStartupGate {")==1
assert "productionDataDirectory: Quickshell.dataDir" in store
assert "TaskOwnedProcessCandidateR3p3b" not in store
assert store.count("todoFile.setText(")==1
assert 'path: todo.legacyAllowedR3p7 ? todo.storagePath : ""' in store
stage=store.split("function stage(result)",1)[1].split("function importNoteTasks(batch)",1)[0]
assert stage.index("!todo.legacyAllowedR3p7")<stage.index("pendingDocument = result.document")
for callback in ("onLoadFailed: function(error) {","onSaved: {","onSaveFailed: function(error) {"):
    assert callback+"\n            if (!todo.legacyAllowedR3p7) return;" in store
for path in ("widgets/TasksW.qml","widgets/ApolloHubW.qml"):
    src=read(path)
    lines=re.findall(r"^\s*todoStore:\s*ApolloHubTodoStore[^\n]*",src,re.M)
    assert lines and all(line.strip()=="todoStore: ApolloHubTodoStore.consumerStore" for line in lines),path
assert "folderPersistentHost: !ApolloHubTodoStore.legacyAllowedR3p7" in read("widgets/TasksW.qml")
assert "readonly property bool admissionReady: false" in router
assert 'function reloadFromDisk(){return false}' in read("services/projects/TaskSharedNativeBridgeR3p4.qml")
assert "TaskProductionReviewPane {" in read("widgets/TasksW.qml")
print("R3P7 singleton selection / no fallback: PASS")
