#!/usr/bin/env python3
"""Real shared-chassis defaults, exact pixels, visible editor hydration, draft isolation."""
import os,tempfile,json
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QObject,QPoint,QPointF,QUrl,Qt
from PySide6.QtGui import QGuiApplication,QColor
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickItem
from PySide6.QtTest import QTest
ROOT=Path(__file__).resolve().parents[2]
app=QGuiApplication([])
with tempfile.TemporaryDirectory(prefix="widget-look-native-") as temp:
    stub=Path(temp)/"Quickshell";stub.mkdir()
    (stub/"qmldir").write_text("module Quickshell\nStub 1.0 Stub.qml\nLazyLoader 1.0 LazyLoader.qml\n")
    (stub/"Stub.qml").write_text("import QtQuick\nItem {}\n")
    (stub/"LazyLoader.qml").write_text("import QtQuick\nLoader { id: deferred; default property alias body: deferred.sourceComponent }\n")
    eng=QQmlApplicationEngine();eng.addImportPath(temp)
    eng.load(QUrl.fromLocalFile(str(ROOT/"tests/components/widget_look_native_harness.qml")))
    assert eng.rootObjects()
    win=eng.rootObjects()[0];QTest.qWait(150)
    def visual_find(item,name):
        if item.objectName()==name:return item
        if isinstance(item,QQuickItem):
            for child in item.childItems():
                found=visual_find(child,name)
                if found is not None:return found
        return None
    def find(item,name):
        v=item.findChild(QObject,name)
        if v is None:v=visual_find(item,name)
        assert v is not None,name
        return v
    def click(item):
        point=item.mapToScene(QPointF(item.width()/2,item.height()/2))
        QTest.mouseClick(win,Qt.LeftButton,Qt.NoModifier,QPoint(round(point.x()),round(point.y())))
        QTest.qWait(90)
    def value(item,key):
        v=item.property(key)
        return v.toVariant() if hasattr(v,"toVariant") else v
    def rgb(c):return c.getRgb()[:3]
    assert win.captureMatches(),"actual mounted shared default values drifted"
    root_before=win.originalJson()
    original=json.loads(root_before)
    assert original["sections"]["textures"]=={"applied":False,"recipe":None}
    ref=find(win,"referenceSharedFrame")
    capture=find(win,"referenceCapturedPreview")
    shot=win.grabWindow()
    # Compare actual mounted chassis pixels for whole fill, outline and visible
    # surrounding 10px halo region; both use exact same native component.
    for y in range(-10,171):
        for x in range(-10,231):
            a=rgb(shot.pixelColor(round(ref.x()+x),round(ref.y()+y)))
            b=rgb(shot.pixelColor(round(capture.x()+x),round(capture.y()+y)))
            assert a==b,(x,y,a,b)
    frame=find(win,"creationStationWidgetFrame")
    click(find(frame,"creationStationMode_saved"))
    pane=find(frame,"creationStationAppearancePane")
    click(find(pane,"creationStationLoadOriginalLook"))
    assert value(frame,"lookBaseline")==original
    assert "NOT ARCHIVED" in find(pane,"creationStationLookStatus").property("text")
    click(find(frame,"creationStationMode_surface"))
    canvas=find(frame,"creationStationCanvasDraft")
    actual=find(frame,"creationStationCanvasLookSpecimen")
    assert actual.isVisible() and actual.property("radius")==0
    assert actual.property("fillColor")==QColor("#1B0623") and actual.property("borderColor")==QColor("#55CFCA")
    assert actual.property("closeGlowSpread")==6 and actual.property("closeGlowOpacity")==.38
    assert canvas.property("cornerRadius")==0 and canvas.property("chamferCut")==0
    assert value(canvas,"appliedTexture") is None or not canvas.property("textureEnabled")
    click(find(frame,"creationStationMode_textures"))
    texture=find(frame,"creationStationLookTextureReceipt")
    assert texture.isVisible() and "NO APPLIED TEXTURE" in texture.property("text")
    click(find(frame,"creationStationMagickMode_fonts"))
    font=find(frame,"creationStationFontDraft")
    catalog=find(frame,"creationStationFontCatalog")
    assert font.property("size")==16 and font.property("colorRole")=="cyan"
    assert not font.property("bold") and not font.property("italic")
    assert frame.property("selectedFontFamily")=="GohuFont 11 Nerd Font Mono"
    assert find(catalog,"creationStationFontSample").property("font").pixelSize()==16
    assert find(catalog,"creationStationFontSample").property("color")==QColor("#55CFCA")
    click(find(frame,"creationStationMagickMode_effects"))
    click(find(frame,"creationStationEffectMode_glow"))
    fx=find(frame,"creationStationLookFxReceipt")
    assert fx.isVisible() and "6px/0.38" in fx.property("text") and "READ-ONLY" in fx.property("text")
    # Derive Noir as a local role change only; do not alter original root or
    # actual installed Colors or unrelated frames.
    click(find(frame,"creationStationMode_palette"))
    palette=find(frame,"creationStationPaletteDraft")
    assert palette.selectRole("black") and palette.editHsv(0,0,.08)
    changed=value(frame,"currentLookDocument")
    assert changed["sections"]["color"]["kind"]=="unsaved-color-draft"
    assert changed["sections"]["color"]["document"]["palette"]["black"]=="#141414"
    assert changed["parent"]["color"]==original["sections"]["color"]
    assert win.originalJson()==root_before and value(frame,"lookBaseline")==original
    click(find(frame,"creationStationMode_surface"))
    actual=find(frame,"creationStationCanvasLookSpecimen")
    assert actual.property("fillColor")==QColor("#141414")
    assert ref.property("fillColor")==QColor("#1B0623") and capture.property("fillColor")==QColor("#1B0623")
    assert canvas.setRadius(24)
    assert value(frame,"currentLookDocument")["sections"]["canvas"]["radius"]==24
    assert not frame.loadOriginalLook(),"unsaved palette must not be dropped silently"
    assert palette.resetSelectedSwatch()
    assert frame.loadOriginalLook()
    assert canvas.property("cornerRadius")==0 and font.property("size")==16
    assert value(frame,"lookBaseline")==original and win.originalJson()==root_before
    win.close()
print("WIDGET_LOOK_NATIVE_PASS actual_defaults=1 pixel_exact=1 canvas_font_hydrated=1 texture_none=1 fx_readonly=1 derived_isolated=1 original_reset=1")
