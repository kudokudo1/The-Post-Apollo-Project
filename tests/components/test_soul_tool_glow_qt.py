"""Real Soul Pane 1 native glyph sampling and pointer states."""
import os
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
shader_pixels=os.environ.get("POST_APOLLO_SOUL_TOOL_HALO_PIXELS")=="1"
if not shader_pixels:os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QObject, QUrl, QPointF, Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickWindow,QQuickItem
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtTest import QTest
app=QGuiApplication([])
engine=QQmlApplicationEngine()
engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("soul_tool_glow_harness.qml").resolve())))
assert engine.rootObjects()
window=engine.rootObjects()[0]
QTest.qWait(400)
def find(name, root=None):
    pending=[root if root is not None else window.contentItem()]
    while pending:
        item=pending.pop()
        if item.objectName()==name:return item
        pending.extend(item.childItems())
    raise AssertionError(name)
def coords(button):
    p=button.mapToScene(QPointF(button.width()/2,button.height()/2))
    return p.toPoint()
def verify(button,glyph,mode):
    label=find("actionButtonRenderedLabel",button)
    assert button.property("label")==glyph and label.property("visible"),mode
    host=button.property("contentItem")
    glow=find("buttonSampledArtworkGlow",button)
    assert glow and glow.property("sourceAttached") and glow.property("requestedVisible"),mode
    assert glow.property("safeSource") is host and button.property("contentGlowSource") is host,mode
    origin=host.mapToItem(glow.parentItem(),QPointF(0,0))
    assert abs(glow.x()-origin.x())<.1 and abs(glow.y()-origin.y())<.1,mode
    assert abs(glow.width()-host.width())<.1 and abs(glow.height()-host.height())<.1,mode
    # Mirrored glyph actual map-to-parent, sampled source captures this child transform.
    left=label.mapToItem(host,QPointF(0,0))
    right=label.mapToItem(host,QPointF(label.width(),0))
    assert left.x()>right.x(),mode
    # Actual visible artwork; this offscreen software renderer does not
    # certify shader blur pixels, only the exact sampled foreground geometry.
    grab=host.grabToImage()
    assert grab is not None,mode
    QTest.qWait(160)
    img=grab.image()
    assert not img.isNull(),mode
    mask=[img.pixelColor(x,y).alpha() for y in range(img.height()) for x in range(img.width())]
    assert max(mask)>150 and sum(a>80 for a in mask)>3,mode
    assert sum(a>80 for a in mask)<len(mask)*.8,mode
    if shader_pixels:
        effectGrab=glow.grabToImage()
        assert effectGrab is not None,mode
        QTest.qWait(180)
        effect=effectGrab.image()
        assert effect.size()==img.size(),mode
        # The actual shader output must favor the intended mirrored
        # foreground stencil over its horizontal reflection. This catches
        # the previous untransformed second silhouette.
        aligned=reflected=0
        for y in range(img.height()):
            for x in range(img.width()):
                a=img.pixelColor(x,y).alpha()
                mirror=img.pixelColor(img.width()-1-x,y).alpha()
                value=effect.pixelColor(x,y).alpha()
                aligned+=a*value
                reflected+=mirror*value
        assert aligned>reflected,(mode,glyph,aligned,reflected)
    return img
for width in (48,108):
    window.setProperty("paneWidth",width);QTest.qWait(140)
    pen=find("soulPaneOneSection_2_button_1");pencil=find("soulPaneOneSection_2_button_2")
    for button,glyph in ((pen,"✒"),(pencil,"✎")):
        QTest.mouseMove(window,QPointF(260,600).toPoint());QTest.qWait(60)
        assert not button.property("hovered")
        verify(button,glyph,"idle")
        QTest.mouseMove(window,coords(button));QTest.qWait(80)
        assert button.property("hovered")
        verify(button,glyph,"hover")
        QTest.mouseClick(window,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,coords(button));QTest.qWait(80)
        assert button.property("selected")
        QTest.mouseMove(window,QPointF(260,600).toPoint());QTest.qWait(60)
        verify(button,glyph,"selected")
    brush=find("soulPaneOneSection_2_button_3")
    assert brush.property("label")=="" and find("soulDrawingToolIcon_brush",brush)
print("PASS: native narrow and wide Pen/Pencil mirrored foreground, exact sampled glow-host registration, hover/selection pointer and unchanged brush")
