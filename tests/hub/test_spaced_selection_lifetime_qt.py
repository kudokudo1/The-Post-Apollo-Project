"""Destroy/recreate real native spaced selection mid-proof; reject delayed warnings."""
import os
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QObject,QUrl,qInstallMessageHandler
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickWindow,QQuickItem
from PySide6.QtTest import QTest

messages=[]
def capture(kind,context,message):
    messages.append(message)
old=qInstallMessageHandler(capture)
app=QGuiApplication([])
engine=QQmlApplicationEngine()
engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("SpacedTextInteractionFixture.qml"))))
assert engine.rootObjects()
window=engine.rootObjects()[0]
QTest.qWait(100)
# Create and dispose multiple ephemeral proof owners in one UI turn.
window.churn()
QTest.qWait(100)
item=window.findChild(QObject,"transientSpaced")
assert item and item.property("surfaceEditor").objectName()=="postApolloSpacedSelection"
# Close during newly invalidated layout, then reopen immediately and let the
# old delayed work settle independently from the new proof.
item.setProperty("width",167)
window.closeChurn()
QTest.qWait(50)
window.churn()
QTest.qWait(120)
item=window.findChild(QObject,"transientSpaced")
assert item and item.property("surfaceEditor").objectName()=="postApolloSpacedSelection"
window.closeChurn()
QTest.qWait(100)
errors=[m for m in messages if "ReferenceError" in m or "TypeError" in m or "Binding loop" in m]
assert not errors,errors
qInstallMessageHandler(old)
print("Native destroy/reopen mid-proof: no delayed errors, replacement proof only PASS")
