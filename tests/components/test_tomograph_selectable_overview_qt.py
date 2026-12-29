"""Actual source-only Tomograph overview native text/scroll/control witness."""
import os
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QObject,QPoint,QPointF,QUrl,Qt,QCoreApplication
from PySide6.QtGui import QGuiApplication,QWheelEvent
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickWindow,QQuickItem
from PySide6.QtTest import QTest

app=QGuiApplication([])
engine=QQmlApplicationEngine()
engine.load(QUrl.fromLocalFile(str(Path(__file__).parents[1]/"fixtures"/"TomographSelectableOverviewFixture.qml")))
assert engine.rootObjects()
window=engine.rootObjects()[0]
overview=window.findChild(QObject,"actualOverview")
viewport=overview.findChild(QObject,"neonScrollPaneViewport")
QTest.qWait(150)

def point(p): return QPoint(round(p.x()),round(p.y()))
def reveal(item): window.reveal(item,viewport); QTest.qWait(50)
def click(p,button=Qt.MouseButton.LeftButton):
    QTest.mouseClick(window,button,Qt.KeyboardModifier.NoModifier,point(p)); QTest.qWait(60)
def key(k,modifier=Qt.KeyboardModifier.NoModifier):
    QTest.keyClick(window,k,modifier); QTest.qWait(20)
def descendants(item):
    for child in item.childItems():
        yield child
        yield from descendants(child)
def surfaces():
    return [o for o in descendants(overview) if o.metaObject().indexOfProperty("surfaceEditor")>=0]
def surface(text):
    return next(o for o in surfaces() if o.property("text")==text and o.isVisible())
def button(label):
    return next(o for o in descendants(overview) if o.metaObject().className().startswith("ActionButton") and o.property("label")==label and o.isVisible())
def menu(item):
    click(window.pointFor(item),Qt.MouseButton.RightButton)
    return next(m for m in item.findChildren(QObject,"postApolloTextMenu") if m.property("opened"))
def drag(item,expected):
    reveal(item)
    editor=item.property("surfaceEditor")
    assert editor is not None
    a,b=window.hitRange(editor,0,len(expected.encode("utf-16-le"))//2).toVariant()
    click(window.pointFor(item)); QTest.qWait(500)
    QTest.mousePress(window,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,point(a))
    QTest.mouseMove(window,point(b),25)
    QTest.mouseRelease(window,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,point(b))
    QTest.qWait(30)
    assert editor.property("selectedText")==expected,repr(editor.property("selectedText"))
    return editor
def choose(popup,index): click(window.menuPoint(popup,index))
def active_count():
    return len([s for s in surfaces() if s.property("surfaceEditor") is not None])

# Only static public source metadata is admitted. Same actual rendered surface
# with selection layer enabled and disabled must be pixel-identical while idle.
initial=active_count()
image=window.grabWindow()
for s in surfaces():s.setProperty("surfaceSelectable",False)
QTest.qWait(60)
assert image==window.grabWindow()
for s in surfaces():s.setProperty("surfaceSelectable",True)
QTest.qWait(60)
title=surface("SOURCE INVENTORY")
drag(title,"SOURCE")
key(Qt.Key.Key_C,Qt.KeyboardModifier.ControlModifier)
assert app.clipboard().text()=="SOURCE"
app.clipboard().setText("sentinel")
popup=menu(title); assert popup.property("count")==9
choose(popup,7)
assert window.property("calls")==1 and window.property("destination")=="notes"
assert window.property("selected")=="SOURCE" and app.clipboard().text()=="sentinel"
assert window.property("instruments")==0
print("Tomograph Inventory actual native partial heading selection and exact Notes route, idle pixel equality PASS; initial layers",initial)

# Source-domain button remains real navigation. Largest current source group
# (46 definitions) mounts only its path overlays, not three per definition.
toggle=button("INSPECT SOURCE DOMAINS")
reveal(toggle); click(window.pointFor(toggle))
group=next(o for o in descendants(overview) if o.metaObject().className().startswith("ActionButton") and str(o.property("label")).startswith("HOSPITAL  "))
reveal(group); click(window.pointFor(group))
QTest.qWait(100)
paths=[s for s in surfaces() if str(s.property("text")).startswith("services/hospital/") and s.property("surfaceEditor") is not None]
assert len(paths)==46,len(paths)
assert active_count()<=initial+48,active_count()
first=paths[0]; path=first.property("text")
drag(first,path)
popup=menu(first); choose(popup,3)
assert app.clipboard().text()==path
drag(first,path)
popup=menu(first); choose(popup,8)
assert window.property("calls")==2 and window.property("destination")=="cherry" and window.property("selected")==path
assert window.property("instruments")==0
# Actual wheel event scrolls the existing viewport and leaves labels intact.
before_y=viewport.property("contentY")
p=window.pointFor(first)
QCoreApplication.sendEvent(window,QWheelEvent(QPointF(p),QPointF(p),QPoint(),QPoint(0,-120),Qt.MouseButton.NoButton,Qt.KeyboardModifier.NoModifier,Qt.ScrollPhase.NoScrollPhase,False))
QTest.qWait(120)
assert viewport.property("contentY")>before_y,(before_y,viewport.property("contentY"))
reveal(group);click(window.pointFor(group));QTest.qWait(80)
assert not any(s.property("surfaceEditor") is not None and str(s.property("text")).startswith("services/hospital/") for s in surfaces())
assert active_count()<=initial+2
# Owner groups keep their existing expansion and only their section headers
# allocate selection layers; repeated basenames are deliberately not duplicated.
owner=button("INSPECT OWNER GROUPS")
reveal(owner);click(window.pointFor(owner));QTest.qWait(60)
assert active_count()<=initial+12
owner_heading=surface("KILL STORE")
drag(owner_heading,"KILL STORE")
popup=menu(owner_heading);choose(popup,3)
assert app.clipboard().text()=="KILL STORE"
owner=button("HIDE OWNER GROUPS");reveal(owner);click(window.pointFor(owner));QTest.qWait(80)
assert active_count()<=initial+2
print("Actual source domain navigation, 46 exact relative paths, pointer copy/Cherry route, wheel scroll and unload PASS")

# Catalog source/ownership is public repository metadata; raw owner-reported
# state remains plain legacy GohuText with no context menu or draft route.
window.setProperty("subjectMode",True);QTest.qWait(100)
source=surface("services/knowledge/KnowledgeExecution.qml")
drag(source,"services/knowledge/KnowledgeExecution.qml")
popup=menu(source);choose(popup,3)
assert app.clipboard().text()=="services/knowledge/KnowledgeExecution.qml"
raw=next(o for o in descendants(overview) if o.metaObject().className().startswith("GohuText") and o.property("text")=="Synthetic private diagnostic")
assert not raw.findChildren(QObject,"postApolloSurfaceSelection")
assert not raw.findChildren(QObject,"postApolloTextMenu")
instrument=button("ACTIVITY")
reveal(instrument);click(window.pointFor(instrument))
assert window.property("instruments")==1 and window.property("selectedInstrument")=="ACTIVITY"
window.setProperty("routesEnabled",False)
drag(source,"services/knowledge/KnowledgeExecution.qml")
popup=menu(source);assert popup.property("count")==7
choose(popup,3)
assert window.property("calls")==2
print("Actual catalog source copy, raw provider exclusion, ACTIVITY control and no-route host PASS")
