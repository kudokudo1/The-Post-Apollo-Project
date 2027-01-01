"""Exact approved asset and native Open action, including marker-only halo."""
import hashlib,os,re
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QPointF,Qt,QUrl
from PySide6.QtGui import QGuiApplication,QColor
from PySide6.QtQml import QQmlApplicationEngine,QQmlProperty
from PySide6.QtQuick import QQuickWindow
from PySide6.QtTest import QTest
root=Path(__file__).resolve().parents[2]
hashes={"diagonal":"a71c7cb29e72c9937c8a31eb9b06c0e67fcdd29dbe976c39f52b96c9444a8dbd","horizontal":"75e0930ef9fff70b7c0aeb93338a59d9ac92fc616188b014729ebb40c83bb62f"}
for kind,expected in hashes.items():
    asset=root/"assets/icons"/f"open-key-{kind}.svg"
    assert hashlib.sha256(asset.read_bytes()).hexdigest()==expected
    mask=asset.with_name(f"open-key-{kind}-markers.svg").read_text()
    assert mask.splitlines()[0]==asset.read_text().splitlines()[0]
    marks=re.findall(r'<path[^>]+/>',mask)
    assert len(marks)==2 and all('#ED981A' in m and m in asset.read_text() for m in marks)
app=QGuiApplication([]);engine=QQmlApplicationEngine()
engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("open_key_harness.qml"))))
assert engine.rootObjects(),"actual QML entrypoints unavailable"
window=engine.rootObjects()[0];QTest.qWait(250)
def walk(i):
    yield i
    for child in i.childItems():yield from walk(child)
def find(name,parent=window.contentItem()):
    return next(i for i in walk(parent) if i.objectName()==name)
def grab(item):
    result=item.grabToImage();QTest.qWait(100);image=result.image();assert not image.isNull();return image
def points(image):
    return [image.pixelColor(x,y) for x in range(image.width()) for y in range(image.height())]
for kind in hashes:
    for size in (16,20,24,32,48):
        item=find(f"{kind}_{size}");pixels=points(grab(item))
        assert pixels[0].alpha()==0
        assert any(p.alpha()>70 and min(p.red(),p.green(),p.blue())>130 for p in pixels)
        assert any(p.alpha()>60 and p.red()>p.green()*1.25 and p.green()>p.blue()*1.2 for p in pixels),(kind,size)
        assert item.property("source").toString().endswith(f"open-key-{kind}.svg")
def click(i,expect=True):
    point=i.mapToScene(QPointF(i.width()/2,i.height()/2)).toPoint()
    QTest.mouseMove(window,point);QTest.qWait(40)
    QTest.mousePress(window,Qt.LeftButton,Qt.NoModifier,point);QTest.qWait(30)
    if expect:assert i.property("pressed")
    QTest.mouseRelease(window,Qt.LeftButton,Qt.NoModifier,point);QTest.qWait(50)
for name,horiz in (("compact",False),("square",False),("wide",True)):
    i=find(name);art=find("openKeyArtwork",i);label=find("actionButtonRenderedLabel",i)
    assert art.property("horizontal")==horiz,(name,art.property("horizontal"))
    assert QQmlProperty.read(i,"border.color").name()=="#ed981a"
    a=art.mapToItem(i,QPointF(0,0));b=label.mapToItem(i,QPointF(0,0))
    assert a.x()>=0 and a.y()>=0 and a.x()+art.width()<=i.width()+.01
    if label.isVisible():
        assert not label.property("truncated"),(name,label.property("width"),label.property("implicitWidth"))
        assert a.x()+art.width()<=b.x()+.01,(name,a,art.width(),b)
        assert b.x()+label.width()<=i.width()+.01
    click(i)
    assert QQmlProperty.read(i,"border.color").name()=="#ed981a" # canonical hover
    QTest.mouseMove(window,QPointF(600,410).toPoint());QTest.qWait(60)
assert window.property("actions")==3
click(find("disabled"),False);assert window.property("actions")==3
assert not any(i.objectName()=="openKeyArtwork" for i in walk(find("ordinary")))
canvas=find("soulCanvasCommand_open");assert find("openKeyArtwork",canvas)
assert canvas.property("idlePrimaryColor").name()=="#ed981a"
click(canvas);assert window.property("openFile")==1
today=find("today")
# Actual TaskToday model delegate, not a synthetic replacement button.
button=next(i for i in walk(today) if i.property("label")=="OPEN" and i.isVisible())
click(button);assert window.property("openTask")==1
witness=find("markerWitness");mask=find("openKeyMarkerMask",witness)
halo=find("openControlHash",witness);art=find("openKeyArtwork",witness)
assert halo.property("safeSource")==mask and halo.property("sourceAttached")
assert not mask.isVisible()
if os.environ.get("PA_REQUIRE_HASH_PIXELS")=="1":
    lit=grab(witness);witness.setProperty("illuminate",False);QTest.qWait(80);unlit=grab(witness)
    # Only orange light is added by the two exact marker shapes. A broad
    # white/cyan/purple key halo cannot pass this color test.
    delta=[]
    for x in range(2,lit.width()-2):
        for y in range(2,lit.height()-2):
            a=lit.pixelColor(x,y);b=unlit.pixelColor(x,y)
            if a.alpha()>b.alpha()+12:delta.append(a)
    assert delta and all(p.red()>p.blue()*1.3 for p in delta), "marker-only actual halo"
if os.environ.get("PA_OPEN_KEY_SCREENSHOT"):
    window.grabWindow().save(os.environ["PA_OPEN_KEY_SCREENSHOT"])
print("Open key exact vectors, native sizes, orange rim, genuine Canvas/Task routes and safe marker mask PASS")
