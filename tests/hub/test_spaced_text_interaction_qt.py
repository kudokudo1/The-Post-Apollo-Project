import os
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickWindow,QQuickItem
from PySide6.QtCore import QObject,QUrl,QPoint,Qt
from PySide6.QtTest import QTest
app=QGuiApplication([])
engine=QQmlApplicationEngine()
engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("SpacedTextInteractionFixture.qml"))))
assert engine.rootObjects()
window=engine.rootObjects()[0]
QTest.qWait(150)
surface=window.findChild(QObject,"sample")
editor=surface.property("surfaceEditor")
assert editor.objectName()=="postApolloSpacedSelection"
image=window.grabWindow()
for y in range(60):
 for x in range(200):
  assert image.pixel(10+x,10+y)==image.pixel(240+x,10+y)
def point(p):return QPoint(round(p.x()),round(p.y()))
def drag(start,end):
 a,b=window.hitRange(editor,start,end).toVariant()
 QTest.mouseClick(window,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,point(a));QTest.qWait(500)
 QTest.mousePress(window,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,point(a))
 QTest.mouseMove(window,point(b),25)
 QTest.mouseRelease(window,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,point(b));QTest.qWait(50)
value=window.property("value")
drag(35,48)
assert editor.property("selectedText")==value[35:48],(editor.property("selectedText"),value[35:48])
QTest.keyClick(window,Qt.Key.Key_C,Qt.KeyboardModifier.ControlModifier)
QTest.qWait(50)
assert app.clipboard().text()==value[35:48],app.clipboard().text()
assert "line-height:125%" not in app.clipboard().mimeData().html().replace(" ","")
# Nonselected first line stays pixel identical while the second is selected.
selected_image=window.grabWindow()
for y in range(19):
 for x in range(200):
  assert selected_image.pixel(10+x,10+y)==selected_image.pixel(240+x,10+y),(x,y)
print("Native spaced second-line selection, plain clipboard and untouched first line PASS")
QTest.mouseClick(window,Qt.MouseButton.RightButton,Qt.KeyboardModifier.NoModifier,QPoint(25,36));QTest.qWait(50)
popup=next(x for x in surface.findChildren(QObject,"postApolloTextMenu") if x.property("opened"))
assert popup.property("count")==9,popup.property("count")
p=window.menuPoint(popup,7);QTest.mouseClick(window,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,point(p));QTest.qWait(50)
assert window.property("calls")==1 and window.property("selected")==value[35:48]
print("Native spaced explicit exact draft handoff PASS")
# Native drag across wrapped line boundary, menu COPY uses plain companion.
drag(20,40)
assert editor.property("selectedText")==value[20:40]
QTest.mouseClick(window,Qt.MouseButton.RightButton,Qt.KeyboardModifier.NoModifier,QPoint(25,36));QTest.qWait(50)
popup=next(x for x in surface.findChildren(QObject,"postApolloTextMenu") if x.property("opened"))
p=window.menuPoint(popup,3);QTest.mouseClick(window,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,point(p));QTest.qWait(50)
assert app.clipboard().text()==value[20:40]
assert "line-height:125%" not in app.clipboard().mimeData().html().replace(" ","")
print("Native spaced wrapped multiline selection and menu plain Copy PASS")

# Resize and new source invalidate old proof/selection and require a fresh
# exact native proof. Unsupported newline/emoji falls back to whole-copy.
window.setProperty("sampleWidth",165);QTest.qWait(150)
editor=surface.property("surfaceEditor")
assert editor.objectName()=="postApolloSpacedSelection"
assert editor.property("selectedText")==""
window.setProperty("value","Unsupported newline\nWith emoji 🌌");QTest.qWait(100)
editor=surface.property("surfaceEditor")
assert editor.objectName()=="postApolloSurfaceSelection"
QTest.mouseClick(window,Qt.MouseButton.RightButton,Qt.KeyboardModifier.NoModifier,QPoint(25,20));QTest.qWait(50)
popup=next(x for x in surface.findChildren(QObject,"postApolloTextMenu") if x.property("opened"))
assert popup.property("count")==7
p=window.menuPoint(popup,6);QTest.mouseClick(window,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,point(p));QTest.qWait(50)
assert app.clipboard().text()==window.property("value")
assert window.property("calls")==1
print("Resize revalidation; unsupported line/emoji exact COPY WHOLE with no handoff PASS")
