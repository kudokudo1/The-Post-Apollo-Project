"""Native shared mark renderer proof for the independent read-only P8 pane."""
import os,json
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickWindow
from PySide6.QtCore import QUrl
from PySide6.QtTest import QTest
app=QGuiApplication([]);engine=QQmlApplicationEngine()
engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("soul_brush_preview_harness.qml").resolve())))
assert engine.rootObjects()
window=engine.rootObjects()[0];QTest.qWait(350)
def find(name,root=None):
    items=[root or find("p8DirectPreview",window.contentItem())]
    while items:
        i=items.pop()
        if i.objectName()==name:return i
        items.extend(i.childItems())
    raise AssertionError(name)
def img(i):
    g=i.grabToImage();QTest.qWait(200);r=g.image();assert not r.isNull();return r
def rgba(i,x,y):return i.pixelColor(x,y).getRgb()
def inkcount(i):return sum(i.pixelColor(x,y).alpha()>0 for y in range(i.height()) for x in range(i.width()))
before=window.state();assert window.brush("#ff0000",20,4,100,100);QTest.qWait(220)
dab=find("soulBrushPreviewDabInk");line=find("soulBrushPreviewStrokeInk");guide=find("soulBrushPreviewGuide");pane=find("p8DirectPreview")
d=img(dab);r=img(find("referenceDab",window.contentItem()));s=img(line)
assert pane.property("fit")==1
left_box=find("soulBrushPreviewDabBox");right_box=find("soulBrushPreviewStrokeBox")
assert abs(left_box.property("color").alphaF()-.30)<.004
assert abs(right_box.property("color").alphaF()-.30)<.004
assert guide.property("opacity")==.30 and dab.property("opacity")==line.property("opacity")==1
assert abs(rgba(img(left_box),2,2)[3]-77)<=2
assert 77<=rgba(img(right_box),2,2)[3]<=132
assert rgba(img(left_box),int(left_box.width())//2,int(left_box.height())//2)==(255,0,0,255)
holes=pane.property("backdropHoles").toVariant()
assert len(holes)==2 and holes[0]["x"]+holes[0]["width"]+2==holes[1]["x"]

# Exact same hard brush dab, including antialiased edge and complete opaque core.
for dy in range(-12,13):
    for dx in range(-12,13):
        assert rgba(d,d.width()//2+dx,d.height()//2+dy)==rgba(r,50+dx,50+dy),(dx,dy)
assert inkcount(s)>inkcount(d)*2
assert window.state()==before
left0=img(find("soulBrushPreviewDabBox"));guide0=img(guide)
assert window.setGuideCoverage(100);QTest.qWait(200)
assert img(find("soulBrushPreviewDabBox"))==left0 and img(guide)!=guide0
assert rgba(img(guide),2,2)==(104,104,104,255)
# The same synthetic accepted receipt changes only the right guide. A stale
# receipt must never paint stars at all, and fixed/live reuse the same sample.
assert window.setGuideCoverage(72) and window.setGuide("checker");QTest.qWait(120)
checkered=img(guide);assert window.setGuide("fixed");window.setProperty("sampleStars",[[.2,.3,5],[.8,.7,4],[.5,.5,3]])
QTest.qWait(160);fixed=img(guide);assert fixed!=checkered and inkcount(fixed)>0
window.setProperty("receiptKey","stale");QTest.qWait(140);stale=img(guide);assert stale!=fixed and len({rgba(stale,x,y) for y in range(stale.height()) for x in range(stale.width())})==1
window.setProperty("receiptKey","exact");assert window.setGuide("live");QTest.qWait(140);assert img(guide)==fixed
assert img(find("soulBrushPreviewDabBox"))==left0
assert window.brush("#00ff00",8,0,40,50);QTest.qWait(200)
d2=img(dab);assert d2!=d and inkcount(d2)<inkcount(d)
assert any(d2.pixelColor(x,y).green()>180 and 0<d2.pixelColor(x,y).alpha()<130 for x in range(d2.width()) for y in range(d2.height()))
# New controls use the real causal path filter and actual soft-edge recipe.
assert window.brush("#ff0000",20,0,100,100);QTest.qWait(160);soft=img(dab)
rawline=img(line);assert window.setStabilizer(100);QTest.qWait(160)
assert img(line)!=rawline and img(dab)==soft
marks=line.property("marks");marks=marks.toVariant() if hasattr(marks,"toVariant") else marks
assert marks[0]["stabilizer"]==100
assert window.setSoftEdge(False);QTest.qWait(160);hard=img(dab)
assert hard!=soft and max(hard.pixelColor(x,y).alpha() for x in range(hard.width()) for y in range(hard.height()))==255
assert window.setSoftEdge(True) and window.setStabilizer(0)
assert window.brush("#00ff00",1000,4,100,100);QTest.qWait(200);assert pane.property("fit")<.2
assert img(dab).width()<1000 and inkcount(img(dab))>0 and inkcount(img(line))>0
assert window.pixel();QTest.qWait(200);p=img(dab);assert inkcount(p)==9
assert all(p.pixelColor(x,y).alpha() in (0,255) for y in range(p.height()) for x in range(p.width()))
window.setSize(42,32);QTest.qWait(200);assert inkcount(img(dab))==9 and inkcount(img(line))>=9
assert find("soulBrushPreviewGuide").parentItem()==find("soulBrushPreviewStrokeBox")
assert window.selectEraser();QTest.qWait(180);assert inkcount(img(dab))<img(dab).width()*img(dab).height()
# Actual canonical stack loader and independent persisted placement.
left=find("p8TestLeftRail",window.contentItem());right=find("p8TestRightRail",window.contentItem())
assert find("soulNumberedPane_8",left) and find("soulPane8BrushPreview",left)
initial=window.layoutState();assert json.loads(initial)["version"]==6
assert window.movePreview();QTest.qWait(160)
assert find("soulNumberedPane_8",right) and find("soulPane8BrushPreview",right)
saved=window.layoutState();assert json.loads(saved)["paneExtents"]["8"]==70
assert window.hidePreview();QTest.qWait(100)
assert window.layoutRestore(saved);QTest.qWait(150)
assert window.layoutState()==saved and find("soulPane8BrushPreview",right)
assert window.layoutRestore(initial);QTest.qWait(150);assert find("soulPane8BrushPreview",left)
print("SOUL_BRUSH_PREVIEW_NATIVE_PASS exact shared brush pixel equality, independent size/color/opacity/density, 1000px fit, grid pixels, right-only guide, erase cutoff, and no artwork changes")
