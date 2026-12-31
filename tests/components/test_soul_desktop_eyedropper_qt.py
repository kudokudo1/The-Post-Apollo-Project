"""Actual native session owner, exact one-shot desktop RGB receipt admission.

No screenshot or external process on the local desktop. The real Wayland
selector/transport is independently exercised by the hosted synthetic-client
fixture, which uses the exact production P2 button and existing helper.
"""
import os
from pathlib import Path
os.environ.pop("WAYLAND_DISPLAY",None) # never sample a real user desktop
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QPointF,Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickWindow
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtTest import QTest
app=QGuiApplication([]);engine=QQmlApplicationEngine()
engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("soul_desktop_eyedropper_harness.qml").resolve())))
assert engine.rootObjects()
win=engine.rootObjects()[0];QTest.qWait(120)
def history():return win.property("history").toVariant()
assert win.prepare() and win.property("hex")=="#112233"
prior=history()
assert not win.settlePick(0,"#1357A9") and history()==prior
assert win.startPick() and not win.startPick()
assert win.settlePick(0,"#1357A9") and win.property("hex")=="#1357A9"
assert len(history())==len(prior)+1 and not win.property("picking")
assert not win.settlePick(0,"#FFFFFF") and win.property("hex")=="#1357A9"
assert win.slotPick("secondary")
old_primary=win.slotHex("primary");prior=history()
assert win.startPick() and win.settlePick(0,"#2468AC")
assert win.slotHex("primary")==old_primary and win.slotHex("secondary")=="#2468AC" and len(history())==len(prior)+1
prior=history()
for code,value in ((1,""),(69,""),(70,""),(65,""),(0,"bad"),(0,"#123456\n#ABCDEF")):
    assert win.startPick() and not win.settlePick(code,value)
    assert history()==prior and win.property("hex")=="#2468AC"
assert win.startPick() and win.slotPick("primary")
prior=history()
assert not win.property("picking") and not win.settlePick(0,"#FFFFFF") and history()==prior
assert win.startPick() and win.newBoard()
assert not win.property("picking") and not win.settlePick(0,"#FFFFFF") and history()==prior
assert win.startPick() and win.toolChange()
assert not win.property("picking") and not win.settlePick(0,"#FFFFFF")
assert win.tempPick()
assert win.startPick() and win.settlePick(0,"#AABBCC") and win.property("tool")=="1:1"
assert win.tempPick() and win.slotPick("transparent")
assert win.startPick() and win.settlePick(0,"#102030")
assert win.property("slot")=="primary" and win.slotHex("primary")=="#102030" and win.property("tool")=="1:1"
assert win.prepare()
prior=history()
def find(name):
    stack=[win.contentItem()]
    while stack:
        i=stack.pop()
        if i.objectName()==name:return i
        stack.extend(i.childItems())
    raise AssertionError(name)
button=find("soulDesktopEyedropperPick")
point=button.mapToScene(QPointF(button.width()/2,button.height()/2)).toPoint()
QTest.mouseClick(win,Qt.LeftButton,Qt.NoModifier,point)
pane=find("soulDesktopEyedropper")
for _ in range(100):
    if pane.property("notice")=="DESKTOP PICKER UNAVAILABLE":break
    QTest.qWait(30)
assert pane.property("notice")=="DESKTOP PICKER UNAVAILABLE" and not pane.property("picking") and history()==prior
print("SOUL_DESKTOP_PICK_SESSION_PASS native one-shot receipt, exact active/retained ink, cancel/stale/refusal, temporary tool return")
