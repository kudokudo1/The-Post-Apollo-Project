"""R0c synthetic QML checklist input and exact source-preservation checks."""
import os
os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
os.environ.setdefault("QT_QUICK_BACKEND", "software")
import json
from pathlib import Path
from tempfile import TemporaryDirectory
from PySide6.QtCore import QUrl, Qt
from PySide6.QtQuick import QQuickItem
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtTest import QTest

app = QGuiApplication([])
engine = QQmlApplicationEngine()
engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("Checklist.qml"))))
assert engine.rootObjects(), "QML load failed"
window = engine.rootObjects()[0]
window.show()
QTest.qWait(100)
results = {}
source = "# Report 🌲\r\n\r\n- [ ] Same\r\n  - [ ] Same\r\n- [x] Done\r\n\r\n```md\r\n- [ ] Example\r\n```\r\n\r\n    - [ ] Indented code\r\n"

def load(value):
    window.setProperty("sourceText", value)
    QTest.qWait(30)

def current():
    return window.property("sourceText")

def click(index):
    # Column layout begins with a text line; derive actual checkbox coordinates.
    items = window.findChildren(QQuickItem, "checkRow")
    controls = items
    controls.sort(key=lambda i: i.mapToScene(i.boundingRect().center()).y())
    assert len(controls) >= index + 1, "checkbox control missing"
    pt = controls[index].mapToScene(controls[index].boundingRect().center()).toPoint()
    QTest.mouseClick(window, Qt.MouseButton.LeftButton, Qt.KeyboardModifier.NoModifier, pt)
    QTest.qWait(30)

def projection():
    load(source)
    assert window.property("completed") == 1
    # Model is deliberately tested via displayed controls rather than JS-array conversion.
    click(1)
    expected = source.replace("  - [ ] Same", "  - [x] Same", 1)
    assert current() == expected, repr(current())
    assert window.property("completed") == 2
    click(0)
    assert current() == expected.replace("- [ ] Same", "- [x] Same", 1)
    assert window.property("completed") == 3

def fenced_only():
    load("```md\n- [ ] Example\n```\n\n    - [ ] Code\n")
    assert window.property("completed") == 0
    assert current().count("[ ]") == 2
    assert window.property("rowCount") == 0

def stale():
    load(source)
    # A QML property-based test entry exercises the same admission function.
    window.setProperty("testExpected", source)
    window.setProperty("testOffset", len("# Report 🌲\r\n\r\n- [".encode("utf-16-le")) // 2)
    newer = "new prefix\n" + source
    load(newer)
    window.setProperty("testSerial", window.property("testSerial") + 1)
    assert window.property("lastAccepted") is False
    assert current() == newer

def reopen():
    load(source)
    click(1)
    expected = current()
    with TemporaryDirectory(prefix="notes-r0c-") as tmp:
        path = Path(tmp) / "synthetic.md"
        path.write_bytes(expected.encode("utf-8"))
        load("")
        load(path.read_bytes().decode("utf-8"))
        assert current() == expected
        assert window.property("completed") == 2

for name, fn in [("duplicate_nested_unicode_crlf", projection), ("fenced_and_indented_code", fenced_only), ("stale_source_denial", stale), ("exact_file_reopen", reopen)]:
    try:
        fn()
        results[name] = {"pass": True}
    except Exception as exc:
        results[name] = {"pass": False, "error": repr(exc)}
print(json.dumps(results, indent=2), flush=True)
window.close()
raise SystemExit(0 if all(v["pass"] for v in results.values()) else 1)
