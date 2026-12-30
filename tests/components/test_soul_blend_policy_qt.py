"""Real Qt Canvas render/readback; synthetic pixels only."""
import os
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickWindow
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtCore import QUrl
from PySide6.QtTest import QTest
app=QGuiApplication([])
engine=QQmlApplicationEngine()
engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("soul_blend_policy_harness.qml").resolve())))
assert engine.rootObjects()
root=engine.rootObjects()[0]
QTest.qWait(500)
assert root.property("completed") and not root.property("failed")
image=root.grabWindow()
assert not image.isNull()
def rgb(i):return image.pixelColor((i%10)*10+5,(i//10)*10+5).getRgb()
assert rgb(0)==(128,128,160,255),rgb(0)
assert rgb(2)==(56,96,144,255),rgb(2)
assert rgb(7)==(136,160,208,255),rgb(7)
assert rgb(9)[0]>rgb(8)[0],(rgb(9),rgb(8))
assert rgb(11)[2]>rgb(10)[2],(rgb(11),rgb(10))
assert len(set(rgb(i) for i in range(17)))>=12
print("PASS: Qt Canvas ImageData actual 17-mode raster composite and independent source layer opacity")
