"""Offscreen QML interaction experiment, synthetic text only.
No live shell imports, user files, or production writer.
"""
import os
os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
os.environ.setdefault("QT_QUICK_BACKEND", "software")
import json
import sys
from pathlib import Path
from tempfile import TemporaryDirectory
from PySide6.QtCore import QPoint, QUrl, Qt
from PySide6.QtGui import QGuiApplication, QTextDocument, QTextBlockFormat
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtTest import QTest

app = QGuiApplication([])
engine = QQmlApplicationEngine()
engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("Interaction.qml"))))
if not engine.rootObjects():
    raise RuntimeError("QML component failed to load")
window = engine.rootObjects()[0]
window.show()
QTest.qWait(100)
results = {}

def click(x, y):
    QTest.mouseClick(window, Qt.MouseButton.LeftButton, Qt.KeyboardModifier.NoModifier, QPoint(x, y))
    QTest.qWait(25)

def run(name, fn):
    try:
        fn()
        results[name] = {"pass": True}
    except Exception as exc:
        results[name] = {"pass": False, "error": repr(exc)}

def markdown():
    return window.property("markdown")

def load(text):
    window.setProperty("inputMarkdown", text)
    window.setProperty("resetSerial", window.property("resetSerial") + 1)
    QTest.qWait(25)

def document():
    d = QTextDocument()
    d.setMarkdown(markdown())
    return d

def find_marker(d, text):
    b = d.begin()
    while b.isValid():
        if b.text() == text:
            return b.blockFormat().marker()
        b = b.next()
    raise AssertionError("missing block")

def select_and_bold():
    load("Synthetic paragraph")
    click(100, 95)
    QTest.keyClick(window, Qt.Key.Key_A, Qt.KeyboardModifier.ControlModifier)
    assert window.property("selection") == "Synthetic paragraph", window.property("selection")
    click(45, 22)
    d = document()
    assert d.toPlainText() == "Synthetic paragraph"
    assert d.begin().begin().fragment().charFormat().fontWeight() >= 700

def checkbox():
    load("- [ ] Synthetic task")
    assert find_marker(document(), "Synthetic task") == QTextBlockFormat.MarkerType.Unchecked
    # This is an explicit adjacent QML checkbox control, not Qt's native marker hit testing.
    click(45, 55)
    assert find_marker(document(), "Synthetic task") == QTextBlockFormat.MarkerType.Checked
    click(45, 55)
    assert find_marker(document(), "Synthetic task") == QTextBlockFormat.MarkerType.Unchecked

def keyboard_edit():
    load("Synthetic")
    click(70, 95)
    QTest.keyClick(window, Qt.Key.Key_End)
    for key in (Qt.Key.Key_Space, Qt.Key.Key_T, Qt.Key.Key_E, Qt.Key.Key_X, Qt.Key.Key_T):
        QTest.keyClick(window, key)
    assert document().toPlainText() == "Synthetic text"
    QTest.keyClick(window, Qt.Key.Key_Z, Qt.KeyboardModifier.ControlModifier)
    assert document().toPlainText() == "Synthetic"
    QTest.keyClick(window, Qt.Key.Key_Z, Qt.KeyboardModifier.ControlModifier | Qt.KeyboardModifier.ShiftModifier)
    assert document().toPlainText() == "Synthetic text"

def reopen():
    load("# Report\n\n- [ ] Synthetic task")
    click(45, 55)
    expected = markdown()
    with TemporaryDirectory(prefix="notes-r0b-") as tmp:
        path = Path(tmp) / "synthetic.md"
        path.write_text(expected, encoding="utf-8")
        load("Different document")
        load(path.read_text(encoding="utf-8"))
        assert find_marker(document(), "Synthetic task") == QTextBlockFormat.MarkerType.Checked
        assert document().toPlainText() == "Report\nSynthetic task"

for name, fn in [("mouse_selection_bold", select_and_bold), ("adjacent_checkbox_control", checkbox), ("keyboard_undo_redo", keyboard_edit), ("synthetic_file_reopen", reopen)]:
    run(name, fn)
print(json.dumps(results, indent=2), flush=True)
window.close()
sys.exit(0 if all(v["pass"] for v in results.values()) else 1)
