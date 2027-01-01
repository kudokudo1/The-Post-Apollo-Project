"""Exact approved asset and native Open action, including marker-only halo."""
import hashlib,os,re,math,xml.etree.ElementTree as ET
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QPointF,QRectF,Qt,QUrl
from PySide6.QtGui import QGuiApplication,QColor,QImage,QPainter,QAccessible
from PySide6.QtSvg import QSvgRenderer
from PySide6.QtQml import QQmlApplicationEngine,QQmlProperty
from PySide6.QtQuick import QQuickWindow
from PySide6.QtTest import QTest
root=Path(__file__).resolve().parents[2]
hashes={"diagonal":"520be2b3b3303122da438b7730503003c319daa957f48134b117ceb52472913b","horizontal":"8618bdeedff5f22bce681ae5dca6afe22d9e724be9ef9be9e3a48b45799e75f8","right":"1e0cecf0b47a30e7da860f0fe33fb37c0ee72bd8abaabe22aa49f06761873a1b"}
def orange_paths(xml):
    def walk(e,transforms=()):
        if e.get("transform"):transforms=(*transforms,e.get("transform"))
        if e.tag.endswith("path") and e.get("fill")=="#ED981A":yield (e.get("d"),transforms)
        for c in e:yield from walk(c,transforms)
    return list(walk(ET.fromstring(xml)))
for kind,expected in hashes.items():
    asset=root/"assets/icons"/f"open-key-{kind}.svg"
    assert hashlib.sha256(asset.read_bytes()).hexdigest()==expected
    # State assets change only the silver front face, never paths, aperture,
    # depth or the existing colored marker artwork.
    front=r"#(?:F2FAFC|B5C9D1|E6F2F5|9DB0BB|FFFFFF|DCF3FA|A4B6C6)"
    for state,ink in (("hover","#ED981A"),("held","#1B0623"),("selected","#C74EC7")):
        variant=asset.with_name(f"open-key-{kind}-{state}.svg")
        assert variant.read_text()==re.sub(front,ink,asset.read_text())
    mask=asset.with_name(f"open-key-{kind}-markers.svg").read_text()
    assert mask.splitlines()[0]==asset.read_text().splitlines()[0]
    marks=orange_paths(mask)
    assert len(marks)==2 and marks==orange_paths(asset.read_text())
    assert marks[0][0].startswith("M50.8") and len(marks[0][1])==1
    assert marks[1][0].startswith("M36.5") and marks[1][1][-1]=="translate(0 2)"
app=QGuiApplication([]);engine=QQmlApplicationEngine()
engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("open_key_harness.qml"))))
assert engine.rootObjects(),"actual QML entrypoints unavailable"
window=engine.rootObjects()[0];QTest.qWait(250)
# Native raster verification of exact transparent channel, lanyard gap and
# marker-only mask placement at the corrected star center. The rear apex
# projects from the visible miter of the unchanged white tip.
def render_svg(path,size=1200):
    renderer=QSvgRenderer(str(path));assert renderer.isValid()
    box=renderer.viewBoxF();height=round(size*box.height()/box.width())
    q=QImage(size,height,QImage.Format_ARGB32_Premultiplied);q.fill(Qt.transparent)
    painter=QPainter(q);painter.setRenderHint(QPainter.Antialiasing)
    renderer.render(painter,QRectF(0,0,size,height));painter.end()
    return q,box
def pixel(kind,im,box,x,y):
    if kind in ("diagonal","right"):
        t=math.radians(-43 if kind=="diagonal" else 43);xx=x-67;yy=y-44;x,y=67+xx*math.cos(t)-yy*math.sin(t),44+xx*math.sin(t)+yy*math.cos(t)
    return im.pixelColor(round((x-box.x())*im.width()/box.width()),round((y-box.y())*im.height()/box.height()))
for kind in hashes:
    file=root/"assets/icons"/f"open-key-{kind}.svg"
    image,box=render_svg(file);mask,_=render_svg(file.with_name(f"open-key-{kind}-markers.svg"))
    for p in (((19.8,46),(100,40.5),(25,44)) if kind=="right" else ((18.5,47),(96,43),(10.55,44))):assert pixel(kind,image,box,*p).alpha()==0
    for p in ((36.5,44),(52.8,39)):
        assert pixel(kind,image,box,*p)==QColor("#ED981A")
        assert pixel(kind,mask,box,*p)==QColor("#ED981A")
    for p in ((28,44),(100,44),(17.3,44)):assert pixel(kind,mask,box,*p).alpha()==0
    if kind=="right":
        # The alternative keeps the same screen-depth vector, not a
        # reflected/rotated old shadow. Visible metal extends behind tip.
        assert pixel(kind,image,box,133.5,44.5).alpha()>180
        assert pixel(kind,image,box,136.3,44.9).alpha()<20
        continue
    apex=(130.891255,44.063340);v=(3.1,4) if kind=="horizontal" else (-.461,5.04)
    length=math.hypot(*v);inside=(-v[1]/length,v[0]/length)
    for t in (.3,.6,.8):
        p=(apex[0]+t*v[0],apex[1]+t*v[1])
        assert pixel(kind,image,box,p[0]+inside[0]*.30,p[1]+inside[1]*.30).alpha()>225
        assert pixel(kind,image,box,p[0]-inside[0]*.36,p[1]-inside[1]*.36).alpha()<20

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
for name,horiz,raw,caption in (("compact",True,"OPEN",""),("square",False,"OPEN",""),("wide",True,"OPEN REFERENCE","OPEN REFERENCE"),("folder",True,"OPEN FOLDER","OPEN FOLDER")):
    i=find(name);art=find("openKeyArtwork",i);label=find("actionButtonRenderedLabel",i)
    assert art.property("horizontal")==horiz,(name,art.property("horizontal"))
    assert i.property("label")==raw and label.property("text")==raw
    assert label.isVisible()==bool(caption),(name,label.isVisible(),label.property("implicitWidth"),i.property("captionFits"))
    assert QAccessible.queryAccessibleInterface(i).text(QAccessible.Text.Name)==raw,(name,QAccessible.queryAccessibleInterface(i).text(QAccessible.Text.Name))
    assert QQmlProperty.read(i,"border.color").name()=="#ed981a"
    a=art.mapToItem(i,QPointF(0,0));b=label.mapToItem(i,QPointF(0,0))
    assert a.x()>=0 and a.y()>=0 and a.x()+art.width()<=i.width()+.01
    if label.isVisible():
        assert not label.property("truncated"),(name,label.property("width"),label.property("implicitWidth"))
        assert a.x()+art.width()<=b.x()+.01,(name,a,art.width(),b)
        assert b.x()+label.width()<=i.width()+.01
    point=i.mapToScene(QPointF(i.width()/2,i.height()/2)).toPoint()
    state=find("openControlArtwork",i)
    assert state.property("inkState")==""
    QTest.mouseMove(window,point);QTest.qWait(60)
    assert state.property("inkState")=="hover"
    QTest.mousePress(window,Qt.LeftButton,Qt.NoModifier,point);QTest.qWait(60)
    assert state.property("inkState")=="held"
    assert QQmlProperty.read(i,"border.color").name()=="#c74ec7"
    QTest.mouseRelease(window,Qt.LeftButton,Qt.NoModifier,point);QTest.qWait(60)
    assert state.property("inkState")=="hover"
    assert QQmlProperty.read(i,"border.color").name()=="#ed981a" # canonical hover
    i.setProperty("selected",True);QTest.qWait(60)
    assert state.property("inkState")=="selected"
    assert QQmlProperty.read(i,"border.color").name()=="#c74ec7"
    i.setProperty("selected",False)
    QTest.mouseMove(window,QPointF(600,410).toPoint());QTest.qWait(60)
assert window.property("actions")==4
click(find("disabled"),False);assert window.property("actions")==4
right=find("rightButton");rightArt=find("openKeyArtwork",right)
assert right.property("rightFacing") and not right.property("horizontalArtwork")
assert rightArt.property("artworkVariant")=="right" and not find("actionButtonRenderedLabel",right).isVisible()
assert QAccessible.queryAccessibleInterface(right).text(QAccessible.Text.Name)=="GO TO"
click(right);assert window.property("actions")==5
rc=find("rightContent");assert find("openKeyArtwork",rc).property("artworkVariant")=="right"
assert not find("openActionRenderedCaption",rc).isVisible()
assert not any(i.objectName()=="openKeyArtwork" for i in walk(find("ordinary")))
canvas=find("soulCanvasCommand_open");assert find("openKeyArtwork",canvas)
assert find("openActionRenderedCaption",canvas).isVisible()
assert find("openActionRenderedCaption",canvas).property("text")=="Open"
assert canvas.property("idlePrimaryColor").name()=="#ed981a"
click(canvas);assert window.property("openFile")==1
today=find("today")
# Actual TaskToday model delegate, not a synthetic replacement button.
button=next(i for i in walk(today) if i.property("label")=="OPEN" and i.isVisible())
assert not find("actionButtonRenderedLabel",button).isVisible()
assert find("openKeyArtwork",button).property("horizontal")
click(button);assert window.property("openTask")==1
for name,variant in (("markerWitness","diagonal"),("rightMarkerWitness","right")):
    witness=find(name);mask=find("openKeyMarkerMask",witness)
    assert mask.property("source").toString().endswith(f"open-key-{variant}-markers.svg")
    assert find("openControlHash",witness).property("safeSource")==mask
witness=find("markerWitness");mask=find("openKeyMarkerMask",witness)
halo=find("openControlHash",witness);art=find("openKeyArtwork",witness)
assert halo.property("safeSource")==mask and halo.property("sourceAttached")
assert not mask.isVisible()
if os.environ.get("PA_REQUIRE_HASH_PIXELS")=="1":
    for witness in (find("markerWitness"),find("rightMarkerWitness")):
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
print("Open key exact approved V16 vectors, true alpha/apex, marker alignment, square diagonal/icon-only and wide horizontal/full caption, native sizes, explicit right key, orange rim and unchanged Canvas/Task routes PASS")
