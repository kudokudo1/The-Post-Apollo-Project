"""Lean legacy prompt fixture intentionally omits optional RED context menu."""
import os
from pathlib import Path
import subprocess
import sys
import tempfile

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
os.environ.setdefault("QT_QUICK_BACKEND", "software")
from PySide6.QtCore import QObject, QPoint, QUrl, Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickItem
from PySide6.QtTest import QTest

root = Path(__file__).resolve().parents[2]
revision = sys.argv[1] if len(sys.argv) > 1 else None
app = QGuiApplication([])
with tempfile.TemporaryDirectory(prefix="prompt-lean-") as directory:
    config = Path(directory)
    bundle = config / "components"
    bundle.mkdir()
    for filename in ("Colors.qml", "GohuText.qml", "AnimatedTextCursor.qml",
                     "PromptTextEditor.qml", "PromptComposerField.qml"):
        path = "components/" + filename
        content = (subprocess.check_output(["git", "show", revision + ":" + path], cwd=root)
                   if revision else (root / path).read_bytes())
        (bundle / filename).write_bytes(content)
    (bundle / "qmldir").write_text(
        "singleton Colors 1.0 Colors.qml\nGohuText 1.0 GohuText.qml\n"
        "AnimatedTextCursor 1.0 AnimatedTextCursor.qml\n"
        "PromptTextEditor 1.0 PromptTextEditor.qml\nPromptComposerField 1.0 PromptComposerField.qml\n")
    assert not (bundle / "TextInteractionMenu.qml").exists()
    assert not (bundle / "PromptCompactInput.qml").exists()
    fixture = config / "Fixture.qml"
    fixture.write_text('''import QtQuick
import QtQuick.Window
import "components"
Window {
    width: 380; height: 170; visible: true
    property string witnessedEditorName: prompt.editor.objectName
    PromptComposerField {
        id: prompt
        objectName: "promptOwner"
        x: 10; y: 10; width: 350; height: 130
        text: "Existing multiline"
        editorObjectName: "promptField"
    }
}''')
    engine = QQmlApplicationEngine()
    engine.load(QUrl.fromLocalFile(str(fixture)))
    assert engine.rootObjects(), "Lean default prompt could not load"
    window = engine.rootObjects()[0]
    QTest.qWait(80)
    owner = window.findChild(QObject, "promptOwner")
    native = window.findChild(QObject, "promptField")
    assert native and native.inherits("QQuickTextEdit")
    assert window.property("witnessedEditorName") == "promptField"
    QTest.mouseClick(window, Qt.MouseButton.LeftButton, Qt.KeyboardModifier.NoModifier, QPoint(32,36))
    QTest.keyClick(window, Qt.Key.Key_End, Qt.KeyboardModifier.ControlModifier)
    QTest.keyClick(window, Qt.Key.Key_Return)
    QTest.qWait(20)
    assert owner.property("text") == "Existing multiline\n"
    assert native.property("activeFocus")
    QTest.keyClick(window, Qt.Key.Key_Escape)
    QTest.qWait(20)
    assert not native.property("activeFocus")
    assert owner.property("text") == "Existing multiline\n"
    print("Lean default shared prompt package without optional menu: load, Enter, Escape and retained draft PASS",
          revision or "working tree")
