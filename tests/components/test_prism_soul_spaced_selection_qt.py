"""Native actual Soul commentary selection, chapter control and owner seam."""
import os
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QObject,QUrl,QPoint,Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickWindow,QQuickItem
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtTest import QTest

app=QGuiApplication([])
engine=QQmlApplicationEngine()
engine.load(QUrl.fromLocalFile(str(Path(__file__).parents[1]/"fixtures"/"PrismSoulSpacingFixture.qml")))
assert engine.rootObjects()
window=engine.rootObjects()[0]
soul=window.findChild(QObject,"actualSoul")
reading=soul.findChild(QObject,"prismSoulReadingPane")
viewport=reading.findChild(QObject,"neonScrollPaneViewport")
QTest.qWait(150)
def walk(r):
    for child in r.childItems():
        yield child
        yield from walk(child)
def point(p):return QPoint(round(p.x()),round(p.y()))
def click(p,button=Qt.MouseButton.LeftButton):
    QTest.mouseClick(window,button,Qt.KeyboardModifier.NoModifier,point(p));QTest.qWait(50)
def surfaces():return [o for o in walk(soul) if o.metaObject().indexOfProperty("surfaceEditor")>=0]
paragraph=next(s for s in surfaces() if s.property("text").startswith("Orange, Pink and Cyan"))
assert paragraph.property("lineHeight")==1.25
editor=paragraph.property("surfaceEditor")
assert editor.objectName()=="postApolloSpacedSelection" and paragraph.property("lineCount")>=2
window.reveal(paragraph,viewport);QTest.qWait(80)
# Actual second-line range measured from native editor; no fixed pixel guess.
value=paragraph.property("text")
first_y=window.hitRange(editor,0,0).toVariant()[0].y()
start=next(i for i in range(len(value)-12) if window.hitRange(editor,i,i).toVariant()[0].y()>first_y+4)
end=start+12
a,b=window.hitRange(editor,start,end).toVariant()
click(a);QTest.qWait(500)
QTest.mousePress(window,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,point(a))
QTest.mouseMove(window,point(b),25)
QTest.mouseRelease(window,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,point(b));QTest.qWait(50)
assert editor.property("selectedText")==value[start:end],(editor.property("selectedText"),value[start:end])
QTest.keyClick(window,Qt.Key.Key_C,Qt.KeyboardModifier.ControlModifier);QTest.qWait(50)
assert app.clipboard().text()==value[start:end]
click(window.pointFor(paragraph),Qt.MouseButton.RightButton)
popup=next(x for x in paragraph.findChildren(QObject,"postApolloTextMenu") if x.property("opened"))
assert popup.property("count")==9
click(window.menuPoint(popup,8))
assert window.property("calls")==1 and window.property("selected")==value[start:end]
chapter=next(o for o in walk(soul) if o.metaObject().className().startswith("ActionButton") and o.property("label")=="ARTIST EYES" and o.isVisible())
assert not chapter.findChildren(QObject,"postApolloSurfaceSelection")
click(window.pointFor(chapter))
assert soul.property("chapterId")!="favorites"
assert window.property("calls")==1
assert not any(s.property("text")==value for s in surfaces())
print("Actual Soul 1.25 paragraph second-line native copy/Cherry callback; original chapter navigation and stale prose teardown PASS")
