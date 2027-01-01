"""Real native pointer scope review; no host/provider activation or grants."""
from pathlib import Path
import os
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QPointF,QUrl,Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtTest import QTest
from PySide6.QtQuick import QQuickItem

app=QGuiApplication([])
engine=QQmlApplicationEngine()
engine.load(QUrl.fromLocalFile(str(Path(__file__).resolve().parent/"fixtures/PhoneSendScopeNative.qml")))
assert engine.rootObjects()
window=engine.rootObjects()[0]
QTest.qWait(200)
def walk(item):
    yield item
    for child in item.childItems(): yield from walk(child)
def find(name):
    return next(i for i in walk(window.contentItem()) if i.objectName()==name)
scope=find("actualPhoneScopeReview")
social=find("phoneSocialScope")
notifications=find("phoneNotificationsScope")
label=find("phoneScopeSource")
assert social.property("selected") and not notifications.property("selected")
assert "EXACT DIRECT CONVERSATION" in label.property("text")

def click(item):
    p=item.mapToScene(QPointF(item.width()/2,item.height()/2)).toPoint()
    QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,p)
    QTest.qWait(100)

click(notifications)
assert scope.property("selectedConsumer")=="notifications-phone"
assert notifications.property("selected") and not social.property("selected")
assert "LIVE NATIVE CARD" in label.property("text")
data=scope.property("scopePreview").toVariant()
assert data["operation"]=="messages.send" and data["canApprove"] is False and data["hasActiveGrant"] is False
click(social)
assert scope.property("selectedConsumer")=="social-phone" and social.property("selected")
window.setProperty("validRequirement",False)
QTest.qWait(100)
assert not social.property("interactive") and not notifications.property("interactive")
click(notifications)
assert scope.property("selectedConsumer")=="social-phone"
assert "UNAVAILABLE" in label.property("text")
window.setProperty("validRequirement",True)
QTest.qWait(100)
assert social.property("interactive") and scope.property("selectedConsumer")=="social-phone"
print("PHONE_SCOPE_REVIEW_NATIVE_PASS // exact independent Social/Notifications scope pointer and closed grant state")
