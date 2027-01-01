"""Native tiny Soul Magick owners and exact compact/state artwork."""
import os,tempfile
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QPointF,QUrl,Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlEngine,QQmlComponent
from PySide6.QtQuick import QQuickWindow
from PySide6.QtTest import QTest
root=Path(__file__).resolve().parents[2]
app=QGuiApplication([])
engine=QQmlEngine();comp=QQmlComponent(engine)
qml='''import QtQuick
import QtQuick.Window
import "../../components"
import "../../widgets"
Window {
    id:w;width:470;height:660;visible:true;color:"#16051f"
    property int size:14
    SoulLayoutDraft{id:draft}
    SoulPaneOneContents {objectName:"actualSoulTools";x:18;y:18;width:48;height:620;draft:draft}
    SoulPaneModeStrip {objectName:"actualSoulModes";x:105;y:18;width:180;paneId:6;draft:draft;availableHeight:20}
    Row {x:105;y:90;spacing:24
        MagickArtwork{objectName:"plainSample";width:w.size;height:width;animationEnabled:false}
        MagickArtwork{objectName:"compactSample";width:w.size;height:width;compactArtwork:true;animationEnabled:false}
    }
    property string compactState:"idle"
    property string compactGlow:"idle"
    MagickArtwork{objectName:"stateSample";x:105;y:155;width:70;height:70;compactArtwork:true;animationEnabled:false;wandState:w.compactState;wandGlowState:w.compactGlow}
}'''
comp.setData(qml.encode(),QUrl.fromLocalFile(str(root/"tests/fixtures/CompactMagickFixture.qml")))
assert comp.isReady(),comp.errorString()
w=comp.create();assert w;QTest.qWait(250)
def walk(i):
    yield i
    for c in i.childItems():yield from walk(c)
def find(name,parent=w.contentItem()):
    return next((i for i in walk(parent) if i.objectName()==name),None)
def grab(i):
    g=i.grabToImage();QTest.qWait(100);out=g.image();assert not out.isNull();return out
def point(i):return i.mapToScene(QPointF(i.width()/2,i.height()/2)).toPoint()
def coverage(im):
    return sum(im.pixelColor(x,y).alpha()>110 for y in range(im.height()) for x in range(im.width()))
plain=find("plainSample");small=find("compactSample")
for n in (14,16,20,22):
    w.setProperty("size",n);QTest.qWait(100)
    assert plain.property("ready") and small.property("ready")
    a,b=grab(plain),grab(small)
    assert b.width()==n and b.height()==n
    assert coverage(b)>coverage(a)*1.1,(n,coverage(a),coverage(b))
    # Visible warm Soul pigment, structural body and true transparency.
    colors=[b.pixelColor(x,y) for x in range(n) for y in range(n)]
    assert any(c.alpha()>100 and c.red()>c.blue()*1.25 and c.green()>c.blue()*1.15 for c in colors)
    assert any(c.alpha()>100 and min(c.red(),c.green(),c.blue())>120 for c in colors)
    assert any(c.alpha()==0 for c in colors)
    if os.environ.get("PA_COMPACT_MAGICK_SCREENSHOT"):
        prefix=os.environ["PA_COMPACT_MAGICK_SCREENSHOT"];a.save(prefix+f".full-{n}.png");b.save(prefix+f".small-{n}.png")
# Actual two opted owners, no third tool substitution.
fx=find("soulPaneOneSection_2_button_6");mode=find("soulPane6Mode_3")
assert fx and mode
for button in (fx,mode):
    art=find("magickArtwork",button);assert art and art.property("compactArtwork") and art.property("ready")
    assert find("magickCompactBase",art) and all(find(f"magickCompactSpark_{i}",art) for i in range(4))
    assert not find("magickBaseArtwork",art)
    pt=point(button);QTest.mouseMove(w,pt);QTest.qWait(70)
    assert art.property("wandState")=="hover" and art.property("wandGlowState")=="hover"
    assert find("magickWandGlowInk",art).property("source").toString().endswith("compact-wand-glow-hover.svg")
    QTest.mousePress(w,Qt.LeftButton,Qt.NoModifier,pt);QTest.qWait(50)
    assert art.property("wandState")=="press"
    QTest.mouseRelease(w,Qt.LeftButton,Qt.NoModifier,pt);QTest.qWait(80)
    assert button.property("selected") and art.property("wandState")=="active"
    QTest.mouseMove(w,QPointF(450,640).toPoint());QTest.qWait(80)
    assert art.property("wandGlowState")=="active"
    if os.environ.get("PA_COMPACT_MAGICK_SCREENSHOT"):
        grab(button).save(os.environ["PA_COMPACT_MAGICK_SCREENSHOT"]+f".{button.objectName()}.png")
other=find("soulPaneOneSection_3_button_2")
assert other and not find("magickArtwork",other),"ordinary selection wand remains its own tool"
state=find("stateSample")
for word,color in (("idle","#e0e8eb"),("hover","#ed981a"),("active","#c74ec7"),("press","#1b0623")):
    w.setProperty("compactState",word);QTest.qWait(80);im=grab(state)
    assert any(im.pixelColor(x,y).name()==color and im.pixelColor(x,y).alpha()>200 for x in range(im.width()) for y in range(im.height())),word
if os.environ.get("PA_COMPACT_MAGICK_SCREENSHOT"):w.grabWindow().save(os.environ["PA_COMPACT_MAGICK_SCREENSHOT"]+".window.png")
print("MAGICK_COMPACT_NATIVE_PASS actual Soul P1/P6 tiny sizes, larger visible strokes, shared states and existing pointers; ordinary selection wand unchanged")
w.close()
