"""Actual Soul P6 layer owner, mirrored editing marker and larger names."""
import os
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
shader_pixels=os.environ.get("POST_APOLLO_SOUL_LAYER_HALO_PIXELS")=="1"
if not shader_pixels:os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QPointF,Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickWindow
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtTest import QTest
app=QGuiApplication([]);engine=QQmlApplicationEngine()
engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("soul_layer_edit_glow_harness.qml").resolve())))
assert engine.rootObjects()
window=engine.rootObjects()[0];QTest.qWait(400)
def find(name,root=None):
    pending=[root if root is not None else window.contentItem()]
    while pending:
        item=pending.pop()
        if item.objectName()==name:return item
        pending.extend(item.childItems())
    raise AssertionError(name)
def click(item):
    assert item.isVisible(),item.objectName()
    p=item.mapToScene(QPointF(item.width()/2,item.height()/2)).toPoint()
    QTest.mouseClick(window,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,p)
    QTest.qWait(120)
def sample(item):
    result=item.grabToImage();assert result is not None
    QTest.qWait(160);im=result.image();assert not im.isNull()
    return im
def marker(id):
    b=find("soulLayerActive_"+id);host=find("soulLayerActiveEditGlowHost_"+id,b);glyph=find("soulLayerActiveEditGlyph_"+id,host);glow=find("modePrimaryGlow",b)
    assert b.property("customArtwork") and host.isVisible()
    assert b.property("customPrimaryGlowSource") is host and glow.property("safeSource") is host
    assert glyph.property("text")=="✎﹏"
    assert glyph.mapToItem(host,QPointF(0,0)).x()>glyph.mapToItem(host,QPointF(glyph.width(),0)).x()
    origin=host.mapToItem(glow.parentItem(),QPointF(0,0))
    assert abs(glow.x()-origin.x())<.1 and abs(glow.y()-origin.y())<.1
    assert abs(glow.width()-host.width())<.1 and abs(glow.height()-host.height())<.1
    im=sample(host);assert max(im.pixelColor(x,y).alpha() for y in range(im.height()) for x in range(im.width()))>120
    if shader_pixels:
        effect=sample(glow);assert effect.size()==im.size()
        aligned=reflected=0
        for y in range(im.height()):
            for x in range(im.width()):
                v=effect.pixelColor(x,y).alpha()
                aligned+=im.pixelColor(x,y).alpha()*v
                reflected+=im.pixelColor(im.width()-1-x,y).alpha()*v
        assert aligned>reflected,(aligned,reflected)
    return b
def text_geometry(id):
    name=find("soulLayerName_"+id);opacity=find("soulLayerOpacity_"+id)
    assert name.property("font").pixelSize()>=11 and opacity.property("font").pixelSize()==10
    assert name.y()>=opacity.y()+opacity.height()-.1 and name.y()+name.height()<=name.parentItem().height()+.1
    assert name.width()>0 and opacity.width()>0
    # Nameplate actual raster and exact stored long label.
    plate=find("soulLayerEntry_"+id);assert sample(plate).width()>0
    return name
for width in (106,220):
    window.setProperty("paneWidth",width);QTest.qWait(200)
    a=find("soulLayerActive_layer-1");click(a);a=marker("layer-1")
    QTest.mouseMove(window,a.mapToScene(QPointF(a.width()/2,a.height()/2)).toPoint());QTest.qWait(100)
    assert a.property("hovered");marker("layer-1")
    name=text_geometry("layer-1");assert name.property("text").startswith("An intentionally long") and name.property("truncated")
    gear=find("soulLayerGear_layer-1")
    assert gear.isVisible() and find("soulLayerGear_layer-2").isVisible()
    assert gear.mapToScene(QPointF(0,0)).x()>find("soulLayerActive_layer-1").mapToScene(QPointF(0,0)).x()
    assert gear.property("bordered") and gear.property("borderThickness")==1
    gi=sample(gear);assert gi.width()>0
    # Actual edge ink at each of four sides in the captured native button.
    for edge in [[(x,0) for x in range(gi.width())],[(x,gi.height()-1) for x in range(gi.width())],[(0,y) for y in range(gi.height())],[(gi.width()-1,y) for y in range(gi.height())]]:
        assert any(gi.pixelColor(x,y).alpha()>100 and gi.pixelColor(x,y).lightness()>35 for x,y in edge)

    menu=gear.property("settingsMenu");assert menu is not None
    click(gear);assert menu.property("visible") and gear.property("selected")
    assert find("soulLayerPropertyName").property("text").startswith("An intentionally long")
    QTest.keyClick(window,Qt.Key_Escape);QTest.qWait(120);assert not menu.property("visible") and gear.property("selected")  # retain chosen layer
    def context(id):
        row=find("soulLayerEntry_"+id);point=row.mapToScene(QPointF(row.width()/2,row.height()/2)).toPoint()
        QTest.mouseClick(window,Qt.RightButton,Qt.NoModifier,point);QTest.qWait(100)
    context("layer-1");lock=find("soulLayerLockAction_layer-1");assert lock.isVisible() and lock.property("text")=="Lock layer"
    click(lock);assert window.property("selectedLocked")
    context("layer-1");assert find("soulLayerLockAction_layer-1").property("text")=="Unlock layer"
    click(find("soulLayerLockAction_layer-1"));assert not window.property("selectedLocked")

    click(find("soulLayerActive_layer-2"));marker("layer-2");text_geometry("layer-2")
    assert find("soulLayerGear_layer-2").isVisible() and find("soulLayerGear_layer-1").isVisible()
    if width==220:
        click(find("soulLayerGear_layer-2"));rename=find("soulLayerPropertyName");click(rename)
        QTest.keyClick(window,Qt.Key_A,Qt.ControlModifier);QTest.keyClick(window,Qt.Key_K);click(find("soulLayerPropertiesApply"));QTest.qWait(140)
        assert find("soulLayerName_layer-2").property("text")=="k"

    if os.environ.get("POST_APOLLO_SOUL_LAYER_PREVIEWS"):
        out=Path(os.environ["POST_APOLLO_SOUL_LAYER_PREVIEWS"]);out.mkdir(parents=True,exist_ok=True)
        assert window.grabWindow().save(str(out/("p6-"+str(width)+("-shader" if shader_pixels else "-software")+".png")))
# The real builder row and locked/confirmed owner lifecycle are unchanged:
# Add 1, Vector 2, Folder 3, Delete 8.
slot2=find("soulPane6SecondRight_2");delete=find("soulPane6SecondRight_8")
assert slot2.property("label")=="◇" and slot2.property("showLabel")
assert find("soulPane6SecondRight_1").property("label")=="+" and find("soulPane6SecondRight_3").property("label")=="▰"
assert not delete.property("showLabel") and delete.property("destructive")
burn=find("burnGlyph",delete);assert burn.property("source").toString().endswith("/assets/icons/burn.svg") and burn.isVisible()
assert delete.property("contentGlowSource") is None
assert find("burnArtworkHashGlow",delete).property("safeSource") is burn
assert window.property("layerCount")==2
click(slot2);assert window.property("layerCount")==3 and window.property("selectedStorageType")=="vector"
assert window.undoDelete() and window.property("layerCount")==2
click(find("soulPane6LowerButton_4"));assert window.property("selectedLocked")
locked=find("soulLayerActive_layer-2")
assert not locked.property("customArtwork") and locked.property("labelText")==""
click(delete);assert window.property("layerCount")==2
click(find("soulPane6LowerButton_4"));assert not window.property("selectedLocked")
assert window.drawMark() and window.property("selectedMarkCount")==1
click(delete);assert window.property("layerCount")==2
assert delete.property("burnArmedState")
QTest.qWait(300);click(delete)
assert window.property("layerCount")==1
assert window.undoDelete() and window.property("layerCount")==2 and window.property("selectedMarkCount")==1
QTest.qWait(2350)
point=delete.mapToScene(QPointF(delete.width()/2,delete.height()/2)).toPoint()
QTest.mouseClick(window,Qt.RightButton,Qt.NoModifier,point);QTest.qWait(120)
assert window.property("layerCount")==1 and delete.property("burnState")=="success"
assert window.undoDelete() and window.property("layerCount")==2 and window.property("selectedMarkCount")==1
print("PASS: P6 actual compact/wide editing glyph aligned, layer selection, hover, fitted text, relocated Delete typed Vector slot2, lock, deliberate second click and undo, all-row bordered gear real lock/unlock and Escape in compact/wide")

