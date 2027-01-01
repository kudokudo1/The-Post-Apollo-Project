#!/usr/bin/env python3
"""Actual managed header seam optics and pointer ownership on private Qt."""
import os,tempfile
from pathlib import Path
import math
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QPointF,QUrl,Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlEngine,QQmlComponent
from PySide6.QtQuick import QQuickWindow
from PySide6.QtTest import QTest

owner=(Path(__file__).resolve().parents[2]/"widgets/CredenzaW.qml").read_text()
assert 'managedHeaderPlasticMaterial: Object.assign({}, shelfMaterial, {seamIllumination: true, carvedContextArtwork: true})' in owner
deck=(Path(__file__).resolve().parents[2]/"widgets/MediaDeckW.qml").read_text()
assert 'managedHeaderPlasticMaterial: Object.assign({}, deck.housingMaterial, {seamIllumination: true' in deck
body=deck.split('objectName: "mediaDeckBodySoulShortcut"',1)[1].split("component ControlBayCrease",1)[0]
assert "seamIllumination: true" in body and "mediaRoundHardware: true" in body
assert 'objectName:"mediaDeckTopCloseRecessLight"' in deck
assert 'capRect:Qt.rect(topCloseCap.x,topCloseCap.y,topCloseCap.width,topCloseCap.height)' in deck
assert 'visible: !cap.powerCloseStyle && cap.opener.enabled' in deck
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
    names=[("managedHeaderSoul","soulPrismRim","soul"),("managedHeaderCube","tesseractPrismRim","cube"),("managedHeaderClose","closePrismRim","close"),("managedHeaderPrism",None,"prism")]
    controls=[]
    for name,old,palette in names:
        b=find(name);controls.append(b)
        assert b.property("moldedSeamIllumination")
        assert b.property("moldedSeamPalette")==palette
        if old: assert not find(old,b).isVisible()
        emitter=find("moldedSeamSpectralEmitter",b)
        assert emitter.isVisible()
        assert find("moldedActionSeamLight",b).clip()
        assert emitter.property("flameMode")== (palette=="soul")
        assert emitter.property("cubeMode")== (palette=="cube")
        assert emitter.property("solidMode")== (palette=="close")
        assert emitter.property("prismMode")== (palette=="prism")
        assert emitter.property("housingSpill")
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
        assert emitter.property("capRect").y()==cap.y()+4
        QTest.mouseRelease(win,Qt.LeftButton,Qt.NoModifier,center(b));QTest.qWait(100)
        if palette=="soul":
            assert b.property("pinned")
            b.dismissInformation()
        if palette=="cube":
            assert win.property("sizeRequests")==1 and win.property("requestedSize")=="expanded"
        if palette=="close":
            assert win.property("closeRequests")==1
        if palette=="prism":
            assert chrome.property("prismOpen") and b.property("selected")
            assert emitter.property("prismOpenMode")
            QTest.mouseClick(win,Qt.LeftButton,Qt.NoModifier,center(b));QTest.qWait(140)
            assert not chrome.property("prismOpen") and emitter.property("prismMode")
        idle()
        assert cap.y()==2 and emitter.property("capRect").y()==6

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
        # Cap interior is unchanged. A subordinate, finite and smooth
        # reflection is allowed only on adjacent housing.
        changed=[];outside=[];covered=[]
        for y in range(y0-6,y0+h+6):
            for x in range(x0-6,x0+w+6):
                if delta(on,off,x,y)<=2:continue
                localx,localy=x-x0,y-y0
                if not(0<=localx<w and 0<=localy<h):outside.append((localx,localy,delta(on,off,x,y)))
                elif cap.x()+1<=localx<cap.x()+cap.width()-1 and cap.y()+1<=localy<cap.y()+cap.height()-1:
                    covered.append((localx,localy))
                else:changed.append((x,y))
        assert outside,(palette,state,"no reflected housing light")
        assert all(-4<=x<w+4 and -4<=y<h+4 and d<=40 for x,y,d in outside),(palette,state,"excess housing light",outside[:20])
        assert not covered,(palette,state,"light appeared over cap",covered[:20])
        assert len(changed)>25,(palette,state,"no illuminated seam",len(changed))
        if state=="idle":
            # Sample the actual deeper bottom gap at its center. Brightness
            # must fall toward the fixed wall, with no isolated hard stroke.
            cx=x0+w//2
            ystart=y0+round(cap.y()+cap.height())
            profile=[delta(on,off,cx,y) for y in range(ystart,y0+h-1)]
            assert len(profile)>=3 and profile[0]>profile[-1]+8,(palette,profile)
            assert all(a>=b-2 for a,b in zip(profile,profile[1:])),(palette,profile)
            assert len(set(profile))>=3,(palette,profile)
            # The core is a narrow source, not a near-opaque band. Actual
            # composited pixels must break the prior broad 188/168/136 plateau.
            assert 60<=profile[0]<=130,(palette,profile)
            assert profile[1]<profile[0]*.85 and profile[2]<profile[0]*.57,(palette,profile)
            reflection=[delta(on,off,cx,y) for y in range(y0+h,y0+h+5)]
            assert 3<=reflection[0]<=30 and reflection[-1]<=2,(palette,reflection)
            assert all(a>=b-2 for a,b in zip(reflection,reflection[1:])),(palette,reflection)
            assert profile[0]>max(reflection)*4,(palette,profile,reflection)
            print("SOFT_SEAM_PROFILE",palette,profile,"HOUSING",reflection)
        colors=[on.pixelColor(x,y) for x,y in changed]
        if palette=="close":assert any(c.red()>c.green()*2 for c in colors)
        elif palette=="prism-open":
            assert any(c.red()>c.green()*1.5 and c.blue()>c.green()*1.5 for c in colors)
        else:
            assert any(c.red()>c.blue()*1.2 and c.green()>c.blue()*1.2 for c in colors)
            assert any(c.blue()>c.green()*1.12 for c in colors)
            if palette=="prism":
                assert any(c.green()>c.red()*1.15 and c.blue()>c.red()*1.15 for c in colors)
                assert any(c.red()>c.green()*1.2 and c.blue()>c.green()*1.2 for c in colors)
        b.setProperty("moldedSeamStrength",strength)
        if os.environ.get("PA_MOLDED_SEAM_GRABS"):
            on.save(str(Path(os.environ["PA_MOLDED_SEAM_GRABS"])/f"seam-{palette}-{state}.png"))
        energy=sum(delta(on,off,x,y) for x,y in changed)
        print("SEAM_PIXELS",palette,state,len(changed),"reflected",len(outside),"max",max(d for _,_,d in outside),"cap",len(covered),"energy",energy)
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

    # The actual pointer-selected Prism retains its established magenta open
    # identity in the crevice while its original glyph remains owner-bound.
    prism=find("managedHeaderPrism");QTest.mouseClick(win,Qt.LeftButton,Qt.NoModifier,center(prism));QTest.qWait(140)
    assert chrome.property("prismOpen") and find("moldedSeamSpectralEmitter",prism).property("prismOpenMode")
    compare_seam(prism,"prism-open","selected",1.5)
    QTest.mouseClick(win,Qt.LeftButton,Qt.NoModifier,center(prism));QTest.qWait(120)
    assert not chrome.property("prismOpen")

    # Round: same reflection follows the circle, not a square halo.
    for name in ("hifiRoundSoul","hifiRoundCube","hifiRoundPrism"):
        b=find(name);assert b.property("moldedSeamIllumination")
        cap=find("moldedActionKeyFace",b);emitter=find("moldedSeamSpectralEmitter",b)
        assert emitter.property("socketRadius")>10 and emitter.property("capRadius")>10
        idle();b.setProperty("moldedSeamStrength",1.0);on=grab()
        b.setProperty("moldedSeamStrength",0.0);off=grab()
        p=b.mapToScene(QPointF(0,0));x0,y0=round(p.x()),round(p.y());w,h=round(b.width()),round(b.height())
        count=0;reflected=0
        for y in range(-4,h+4):
            for x in range(-4,w+4):
                if delta(on,off,x0+x,y0+y)<=2:continue
                count+=1
                radius=math.hypot(x+.5-w/2,y+.5-h/2)
                if radius>w/2:
                    reflected+=1
                    assert radius<w/2+4 and delta(on,off,x0+x,y0+y)<=30,(name,"excess reflection",x,y)
                assert math.hypot(x+.5-cap.x()-cap.width()/2,y+.5-cap.y()-cap.height()/2)>=cap.width()/2-1,(name,"cap leak",x,y)
        assert count>20 and reflected>5,(name,count,reflected)
        b.setProperty("moldedSeamStrength",1.5)
        QTest.mouseMove(win,center(b));QTest.qWait(60)
        QTest.mousePress(win,Qt.LeftButton,Qt.NoModifier,center(b));QTest.qWait(40)
        assert b.property("pressed") and cap.y()==6
        assert not find("moldedActionRoundRimGlow",b).isVisible()
        QTest.mouseRelease(win,Qt.LeftButton,Qt.NoModifier,center(b));QTest.qWait(60)
        if name=="hifiRoundSoul":
            assert b.property("pinned");b.dismissInformation()
        elif name=="hifiRoundCube": assert win.property("trayResizeRequests")==1
        else:
            assert win.property("trayPrismOpen") and emitter.property("prismOpenMode")
            QTest.mouseClick(win,Qt.LeftButton,Qt.NoModifier,center(b));QTest.qWait(90)
            assert not win.property("trayPrismOpen")
        idle();b.setProperty("moldedSeamStrength",1.0)
        print("ROUND_SEAM_PIXELS",name,count,"reflected",reflected,"cap untouched")
    # Actual tiny cast geometry: no fictional light if the slot is fully
    # occluded; four-pixel travel exposes a smooth field only in the hole.
    cast=find("hifiCastEmitter");slot=find("hifiCastSlot")
    p=slot.mapToScene(QPointF(0,0));x0,y0=round(p.x()),round(p.y())
    cast.setProperty("strength",1.5);idle();on=grab()
    cast.setProperty("strength",0.0);off=grab()
    assert all(delta(on,off,x0+x,y0+y)<=2 for x in range(14) for y in range(38))
    win.setProperty("castMoved",True);cast.setProperty("strength",1.5);on=grab()
    cast.setProperty("strength",0.0);off=grab()
    # Exclude the legitimate rounded cut corners; the cap interior
    # itself remains exactly unchanged by the slot illumination.
    assert all(delta(on,off,x0+x,y0+y)<=2 for x in range(5,14) for y in range(3,35))
    profile=[delta(on,off,x0+x,y0+19) for x in range(4)]
    assert profile[-1]>profile[0]+8 and len(set(profile))>=3,profile
    assert 60<=profile[-1]<=145 and profile[-2]<profile[-1]*.87,profile
    if os.environ.get("PA_MOLDED_SEAM_GRABS"):
        on.save(str(Path(os.environ["PA_MOLDED_SEAM_GRABS"])/"cast-exposed.png"))
    print("HIFI_CAST_SLOT_PROFILE",profile)
    cast.setProperty("strength",1.5)

    # Existing physical material without the opt-in must keep the former
    # exact overlay and palette, with visible paint beyond the allocation.
    win.setProperty("seamEnabled",False);QTest.qWait(200)
    for b,(_,old,palette) in zip(controls,names):
        assert not b.property("moldedSeamIllumination")
        if not old: continue # legacy hardware Prism has its exact old artwork
        assert find(old,b).isVisible()
        b.setProperty("moldedSeamStrength",1.0);old_on=grab()
        b.setProperty("moldedSeamStrength",0.0);off=grab()
        p=b.mapToScene(QPointF(0,0));x0,y0=round(p.x()),round(p.y())
        w,h=round(b.width()),round(b.height())
        assert any(delta(old_on,off,x,y)>4 for y in range(y0-4,y0+h+4) for x in range(x0-4,x0+w+4)
            if not (x0<=x<x0+w and y0<=y<y0+h)),palette
        b.setProperty("moldedSeamStrength",1.0)
    if os.environ.get("PA_MOLDED_SEAM_GRABS"):
        grab().save(str(Path(os.environ["PA_MOLDED_SEAM_GRABS"])/"legacy-header.png"))
    print("MOLDED_HEADER_SEAM_NATIVE_PASS actual header; subtle bounded housing reflection, unchanged cap, exact Prism spectrum, pointer and legacy")
