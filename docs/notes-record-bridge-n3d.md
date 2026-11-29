# N3d // Native record bridge, disposable qualification

The native Quickshell Process bridge now invokes actual SQLite operations on an explicit synthetic fixture. This is not a fake transport or mock data response; all 14 operation families use the record backend, but the fixture-only admission boundary prevents live notebook access. It is not mounted in TASKS or Apollo Hub. The existing JSON writer remains authoritative. No automatic migration or production writer admission.

The request envelope carries protocol, request ID, operation, explicit fixture path and exact argument fields on stdin. The process returns a correlated result only after the backend transaction has returned. A one-flight lifecycle joins stdout completion and child exit; unknown write results lock further writes in that bridge instance, and reads remain possible. Cancellation does not imply rollback; a successful transaction may precede loss of its response. No automatic retry. The lock is in-memory only, not a durable production authority gate. If callbacks fail to drain, the bridge stays busy rather than launching a competing child. Native callback order and process termination need real Quickshell verification.

## Native rehearsal (after merge and pull)

From the repository root:
```sh
python3 -I -B scripts/notes/record_bridge_fixture.py --new-fixture
qs -p "$PWD/NotesRecordBridgeHarnessN3d.qml"
```
Paste the printed disposable path in the panel. Try CATALOG, SEARCH, READ N1, CREATE, CATALOG, CANCEL. Close the separate test configuration when finished. Do not point it at your own notebook. Fixture data is synthetic and does not enter the actual Notes UI.

## Tests and limitations

Python CI invokes real subprocesses for each operation and verifies persistence, refusal, and fixture-only admission. Node tests exercise exit/stream permutations, response correlation, cancellation and unknown-write lock. Neither launches Quickshell. The fixture path/marker guard is a test convention, not an OS security boundary against a malicious same-user process. Full editor adapter, scalable graph paging, durable admission, migration backup and rollback remain outstanding. Production must not use this fixture API as a permanent authority mechanism.
