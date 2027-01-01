#!/usr/bin/env python3
"""Actual managed Credenza header: carved state, physical input, independent pixel planes."""
import json,os,re,tempfile
from pathlib import Path
from xml.etree import ElementTree as ET
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QPointF,QUrl,Qt
from PySide6.QtGui import QGuiApplication,QColor
from PySide6.QtQml import QQmlEngine,QQmlComponent
from PySide6.QtQuick import QQuickWindow
from PySide6.QtTest import QTest

ROOT=Path(__file__).resolve().parents[2]
assert "seamIllumination: true, carvedContextArtwork: true" in (ROOT/"widgets/CredenzaW.qml").read_text()
# Verify the wire-only model faithfully uses every original V14-A stroke.
source=(ROOT/"components/CubeHardwareLineArtwork.js").read_text()
lines=json.loads(re.search(r"const LINES=(.*?);",source).group(1))
svg=ET.parse(ROOT/"assets/resize/cube-v14a.svg").getroot()
group=next(g for g in svg if g.tag.endswith("g") and g.get("stroke-width")=="1.65")
expected=[]
for e in group:
    if e.tag.endswith("path"):
        expected.append(dict(d=e.get("d"),role={"#55CFCA":4,"#C74EC7":7,"#F2BE4E":2}[e.get("stroke")]))
    else:
        t=re.fullmatch(r"translate\(([^ ]+) ([^ ]+)\) rotate\(([^)]+)\)",e.get("transform"))
        expected.append(dict(d=e[0].get("d"),role=2,transform=list(map(float,t.groups()))))
assert lines==expected

app=QGuiApplication([])
with tempfile.TemporaryDirectory(prefix="carved-context-") as d:
    stub=Path(d)/"Quickshell";stub.mkdir()
    (stub/"qmldir").write_text("module Quickshell\nStub 1.0 Stub.qml\nLazyLoader 1.0 LazyLoader.qml\n")
    (stub/"Stub.qml").write_text("import QtQuick\nItem {}\n")
    (stub/"LazyLoader.qml").write_text("import QtQuick\nLoader { id: deferred; default property alias body: deferred.sourceComponent }\n")
    eng=QQmlEngine();eng.addImportPath(d)
    co=QQmlComponent(eng,QUrl.fromLocalFile(str(Path(__file__).with_name("molded_header_seam_harness.qml"))))
    assert not co.isError(),co.errorString()
    win=co.create();assert isinstance(win,QQuickWindow)
    win.setProperty("carvedContextEnabled",True);QTest.qWait(200)
    def find(name,owner=None):
        pending=[owner if owner is not None else win.contentItem()]
        while pending:
            i=pending.pop()
            if i.objectName()==name:return i
            pending.extend(i.childItems())
        return None
    chrome=find("seamChrome")
    def art(b):return find("carvedContextArtwork",b)
    def cap(b):return find("moldedActionKeyFace",b)
    def position(b):return b.mapToScene(QPointF(b.width()/2,b.height()/2)).toPoint()
    def leave():QTest.mouseMove(win,QPointF(12,390).toPoint());QTest.qWait(120)
    def hover(b):QTest.mouseMove(win,position(b));QTest.qWait(120);assert b.property("hovered")
    def press(b):QTest.mousePress(win,Qt.LeftButton,Qt.NoModifier,position(b));QTest.qWait(100);assert b.property("pressed") and cap(b).y()==6
    def release(b):QTest.mouseRelease(win,Qt.LeftButton,Qt.NoModifier,position(b));QTest.qWait(140);assert not b.property("pressed") and cap(b).y()==2
    def grab():QTest.qWait(100);return win.grabWindow()
    def pixels(a,im):
        at=a.mapToScene(QPointF(0,0));scale=win.devicePixelRatio()
        for y in range(round(at.y()*scale),round((at.y()+a.height())*scale)):
            for x in range(round(at.x()*scale),round((at.x()+a.width())*scale)):
                yield im.pixelColor(x,y)
    def energy(a):
        core=find("carvedContextCore",a);halo=find("carvedContextGlow",a)
        core.setVisible(False);on=grab();halo.setVisible(False);off=grab()
        halo.setVisible(True);core.setVisible(True);QTest.qWait(100)
        return sum(abs(p.red()-q.red())+abs(p.green()-q.green())+abs(p.blue()-q.blue()) for p,q in zip(pixels(a,on),pixels(a,off)))
    def core_count(a,ink):
        halo=find("carvedContextGlow",a);halo.setVisible(False);im=grab();halo.setVisible(True);QTest.qWait(80)
        c=QColor(ink)
        return sum(max(abs(p.red()-c.red()),abs(p.green()-c.green()),abs(p.blue()-c.blue()))<61 for p in pixels(a,im))
    def state(b,core,glow,strength,palette):
        a=art(b);assert a and a.property("coreState")==core and a.property("glowState")==glow
        assert abs(a.property("glowStrength")-strength)<.001
        assert b.property("moldedSeamPalette")==palette
        assert cap(b).property("color").name()=="#301c3a"
        assert not find("moldedIconUpperCut",b) and not find("moldedIconLowerLip",b)
        return a
    assert not find("hifiRoundPrism").property("carvedArtworkEnabled")
    assert not find("hifiRoundCube").property("carvedArtworkEnabled")
    for name,palette,open_palette in (("managedHeaderPrism","prism","prism-open"),("managedHeaderCube","cube","cube-pressed")):
        b=find(name);assert b.property("carvedArtworkEnabled");leave()
        a=state(b,"idle","idle",.35,palette);idle=energy(a);assert idle>0
        hover(b);state(b,"hover","hover",.65,palette);hot=energy(a);assert hot>idle
        assert core_count(a,"#ED981A")>1
        press(b);state(b,"cut","hover",.85,palette);held=energy(a);assert held>hot
        assert core_count(a,"#ED981A")==0
        release(b)
        if palette=="cube":
            assert win.property("sizeRequests")==1 and not chrome.property("tesseractOpen")
            leave();QTest.qWait(500);hover(b);press(b);QTest.qWait(1000)
            assert chrome.property("tesseractOpen")
            state(b,"cut","open",1,open_palette);release(b)
        else:assert chrome.property("prismOpen")
        state(b,"open","open",1,open_palette);assert core_count(a,"#C74EC7")>1
        leave();state(b,"open","open",1,open_palette)
        QTest.qWait(500);hover(b);press(b);state(b,"cut","open",1,open_palette)
        if palette=="cube":QTest.qWait(1000)
        release(b);leave();state(b,"idle","idle",.35,palette)
        assert not chrome.property("prismOpen") and not chrome.property("tesseractOpen")
        print("CARVED_CONTEXT_RENDER_ENERGY",palette,idle,hot,held)
    assert win.property("sizeRequests")==1
    win.close()
print("CREDENZA_CARVED_CONTEXT_NATIVE_PASS actual header, exact idle/hover/press/open core+glow pixels, original housing seam, short resize and held Tesseract menu")
