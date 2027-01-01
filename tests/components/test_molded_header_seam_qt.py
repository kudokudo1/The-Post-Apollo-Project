#!/usr/bin/env python3
"""Actual managed header seam optics and pointer ownership on private Qt."""
import os,tempfile
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QPointF,QUrl,Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlEngine,QQmlComponent
from PySide6.QtQuick import QQuickWindow
from PySide6.QtTest import QTest

owner=(Path(__file__).resolve().parents[2]/"widgets/CredenzaW.qml").read_text()
assert 'managedHeaderPlasticMaterial: Object.assign({}, shelfMaterial, {seamIllumination: true})' in owner
app=QGuiApplication([])
with tempfile.TemporaryDirectory(prefix="molded-header-") as d:
    stub=Path(d)/"Quickshell";stub.mkdir()
    (stub/"qmldir").write_text("module Quickshell\nStub 1.0 Stub.qml\nLazyLoader 1.0 LazyLoader.qml\n")
    (stub/"Stub.qml").write_text("import QtQuick\nItem {}\n")
    (stub/"LazyLoader.qml").write_text("import QtQuick\nLoader { id: deferred; default property alias body: deferred.sourceComponent }\n")
    eng=QQmlEngine();eng.addImportPath(d)
    co=QQmlComponent(eng,QUrl.fromLocalFile(str(Path(__file__).with_name("molded_header_seam_harness.qml").resolve())))
    assert not co.isError(),co.errorString()
    win=co.create();assert isinstance(win,QQuickWindow),co.errorString()
    QTest.qWait(400)
    def find(name,root=None):
        pending=[root if root is not None else win.contentItem()]
        while pending:
            i=pending.pop()
            if i.objectName()==name:return i
            pending.extend(i.childItems())
        raise AssertionError(name)
    def center(i):return i.mapToScene(QPointF(i.width()/2,i.height()/2)).toPoint()
    def idle():
        QTest.mouseMove(win,QPointF(12,390).toPoint());QTest.qWait(180)
    def grab():
        QTest.qWait(180);im=win.grabWindow();assert not im.isNull();return im
    def delta(a,b,x,y):
        c=a.pixelColor(x,y);d=b.pixelColor(x,y)
        return max(abs(c.red()-d.red()),abs(c.green()-d.green()),abs(c.blue()-d.blue()))
    chrome=find("seamChrome")
    names=[("managedHeaderSoul","soulPrismRim","soul"),("managedHeaderCube","tesseractPrismRim","cube"),("managedHeaderClose","closePrismRim","close")]
    controls=[]
    for name,old,palette in names:
        b=find(name);controls.append(b)
        assert b.property("moldedSeamIllumination")
        assert b.property("moldedSeamPalette")==palette
        assert not find(old,b).isVisible()
        emitter=find("moldedSeamSpectralEmitter",b)
        assert emitter.isVisible()
        assert find("moldedActionSeamLight",b).clip()
        assert emitter.property("flameMode")== (palette=="soul")
        assert emitter.property("cubeMode")== (palette=="cube")
        assert emitter.property("solidMode")== (palette=="close")
        # Live hover ramps the exact existing light intensity; no new pointer
        # surface. Real press still moves the cap four physical pixels.
        idle();assert abs(b.property("moldedSeamStrength")-1)<.01
        QTest.mouseMove(win,center(b));QTest.qWait(100)
        assert b.property("hovered") and abs(b.property("moldedSeamStrength")-1.5)<.01
        assert find("moldedActionKeyFace",b).property("color").name()=="#301c3a"
        if palette=="soul":
            assert find("soulArtwork",b).property("source").toString().endswith("soul-kudo-compact.svg")
        if palette=="cube": assert not find("resizeCubeContrast",b).isVisible()
        QTest.mousePress(win,Qt.LeftButton,Qt.NoModifier,center(b));QTest.qWait(90)
        cap=find("moldedActionKeyFace",b)
        assert b.property("pressed") and cap.y()==6
        assert cap.property("color").name()=="#301c3a"
        if palette=="close":assert b.property("foregroundColor")==b.property("hoverForegroundColor")
        assert emitter.y()==cap.y()-2
        QTest.mouseRelease(win,Qt.LeftButton,Qt.NoModifier,center(b));QTest.qWait(100)
        if palette=="soul":
            assert b.property("pinned")
            b.dismissInformation()
        if palette=="cube":
            assert win.property("sizeRequests")==1 and win.property("requestedSize")=="expanded"
        if palette=="close":
            assert win.property("closeRequests")==1
        idle()
        assert cap.y()==2 and emitter.y()==0

    # Native comparative pixel witness: only toggle each emitter's intensity
    # while everything else (including native glyph, cap and all other
    # controls) stays identical. Compare the actual window, not an item grab
    # that would hide the pre-existing overflowing light outside its bounds.
    def compare_seam(b,palette,state,strength):
        b.setProperty("moldedSeamStrength",strength)
        on=grab()
        b.setProperty("moldedSeamStrength",0.0);off=grab()
        p=b.mapToScene(QPointF(0,0));cap=find("moldedActionKeyFace",b)
        x0,y0=round(p.x()),round(p.y());w,h=round(b.width()),round(b.height())
        # All pixels within the cap face and all pixels outside the socket
        # must be literally unchanged: only the exposed crevice illuminates.
        changed=[];outside=[];covered=[]
        for y in range(y0-6,y0+h+6):
            for x in range(x0-6,x0+w+6):
                if delta(on,off,x,y)<=2:continue
                localx,localy=x-x0,y-y0
                if not(0<=localx<w and 0<=localy<h):outside.append((localx,localy))
                elif cap.x()+1<=localx<cap.x()+cap.width()-1 and cap.y()+1<=localy<cap.y()+cap.height()-1:
                    covered.append((localx,localy))
                else:changed.append((x,y))
        assert not outside,(palette,state,"light leaked onto housing",outside[:20])
        assert not covered,(palette,state,"light appeared over cap",covered[:20])
        assert len(changed)>25,(palette,state,"no illuminated seam",len(changed))
        colors=[on.pixelColor(x,y) for x,y in changed]
        if palette=="close":assert any(c.red()>c.green()*2 for c in colors)
        else:
            assert any(c.red()>c.blue()*1.2 and c.green()>c.blue()*1.2 for c in colors)
            assert any(c.blue()>c.green()*1.12 for c in colors)
        b.setProperty("moldedSeamStrength",strength)
        if os.environ.get("PA_MOLDED_SEAM_GRABS"):
            on.save(str(Path(os.environ["PA_MOLDED_SEAM_GRABS"])/f"seam-{palette}-{state}.png"))
        energy=sum(delta(on,off,x,y) for x,y in changed)
        print("SEAM_PIXELS",palette,state,len(changed),"outside",len(outside),"cap",len(covered),"energy",energy)
        return energy
    for b,(_,old,palette) in zip(controls,names):
        idle();rest_energy=compare_seam(b,palette,"idle",1.0)
        QTest.mouseMove(win,center(b));QTest.qWait(100)
        hover_energy=compare_seam(b,palette,"hover",1.5)
        assert hover_energy>rest_energy*1.10,(palette,rest_energy,hover_energy)
        # Capture held position without creating another owner operation.
        # Press/hold briefly can open a Tesseract menu; switch to a right
        # press on Tesseract, and cancel all held operations outside the key.
        button=Qt.RightButton if palette=="cube" else Qt.LeftButton
        QTest.mousePress(win,button,Qt.NoModifier,center(b));QTest.qWait(30)
        assert b.property("pressed")
        compare_seam(b,palette,"held",1.5)
        loc=QPointF(12,390).toPoint()
        QTest.mouseMove(win,loc);QTest.mouseRelease(win,button,Qt.NoModifier,loc);idle()
        b.dismissInformation() if palette=="soul" else None
        b.setProperty("moldedSeamStrength",1.0)

    # Existing physical material without the opt-in must keep the former
    # exact overlay and palette, with visible paint beyond the allocation.
    win.setProperty("seamEnabled",False);QTest.qWait(200)
    for b,(_,old,palette) in zip(controls,names):
        assert not b.property("moldedSeamIllumination") and find(old,b).isVisible()
        b.setProperty("moldedSeamStrength",1.0);old_on=grab()
        b.setProperty("moldedSeamStrength",0.0);off=grab()
        p=b.mapToScene(QPointF(0,0));x0,y0=round(p.x()),round(p.y())
        w,h=round(b.width()),round(b.height())
        assert any(delta(old_on,off,x,y)>4 for y in range(y0-4,y0+h+4) for x in range(x0-4,x0+w+4)
            if not (x0<=x<x0+w and y0<=y<y0+h)),palette
        b.setProperty("moldedSeamStrength",1.0)
    if os.environ.get("PA_MOLDED_SEAM_GRABS"):
        grab().save(str(Path(os.environ["PA_MOLDED_SEAM_GRABS"])/"legacy-header.png"))
    print("MOLDED_HEADER_SEAM_NATIVE_PASS actual shared header; no outside or face illumination, preserved palette/hover/travel/pointer and legacy")
