#!/usr/bin/env python3
"""Actual PX3 tray, bean hit contour, native pixel and pointer proof."""
import os, tempfile, math
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QPointF,QPoint,QUrl,Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlEngine,QQmlComponent
from PySide6.QtQuick import QQuickWindow
from PySide6.QtTest import QTest

app=QGuiApplication([])
with tempfile.TemporaryDirectory(prefix="px3-bean-") as d:
    stub=Path(d)/"Quickshell";stub.mkdir()
    (stub/"qmldir").write_text("module Quickshell\nStub 1.0 Stub.qml\nLazyLoader 1.0 LazyLoader.qml\n")
    (stub/"Stub.qml").write_text("import QtQuick\nItem {}\n")
    (stub/"LazyLoader.qml").write_text("import QtQuick\nLoader { id: deferred; default property alias body: deferred.sourceComponent }\n")
    eng=QQmlEngine();eng.addImportPath(d)
    co=QQmlComponent(eng,QUrl.fromLocalFile(str(Path(__file__).with_name("px3_bean_seam_harness.qml").resolve())))
    assert not co.isError(),co.errorString()
    win=co.create();assert isinstance(win,QQuickWindow),co.errorString()
    QTest.qWait(450)
    def find(name,root=None):
        pending=[root if root is not None else win.contentItem()]
        while pending:
            i=pending.pop()
            if i.objectName()==name:return i
            pending.extend(i.childItems())
        raise AssertionError(name)
    def grab():
        QTest.qWait(180);im=win.grabWindow();assert not im.isNull();return im
    def delta(a,b,x,y):
        c=a.pixelColor(x,y);d=b.pixelColor(x,y)
        return max(abs(c.red()-d.red()),abs(c.green()-d.green()),abs(c.blue()-d.blue()))
    def point(item,x,y):
        return item.mapToScene(QPointF(x,y)).toPoint()
    def far_idle():
        QTest.mouseMove(win,QPoint(10,10));QTest.qWait(180)
    keys=[]
    for name,palette,kind in (("mediaDeckContextX","prism","prism"),("mediaDeckContextY","cube","tesseract")):
        b=find(name);keys.append(b)
        assert b.property("moldedSeamIllumination") and b.property("moldedSeamPalette")==palette
        socket=find("moldedBeanKeySocket",b);cap=find("moldedBeanKeyFace",b)
        emitter=find("moldedBeanSpectralEmitter",b)
        assert b.property("containmentMask")==socket
        assert emitter.property("housingSpill")
        # Pixel proof: actual cap and socket native FillContains. The
        # light cannot leak far from the concave contour or wash cap.
        far_idle()
        b.setProperty("moldedSeamStrength",0)
        dark=grab()
        b.setProperty("moldedSeamStrength",1)
        lit=grab()
        p=point(socket,0,0)
        peak=0;spill=0;cap_peak=0;far_peak=0;concavity_spill=0
        for j in range(-5,math.ceil(socket.height())+5):
            for i in range(-5,math.ceil(socket.width())+5):
                q=QPointF(i+.5,j+.5)
                capq=QPointF(q.x()-cap.x(),q.y()-cap.y())
                oncap=all(cap.contains(QPointF(capq.x()+a,capq.y()+f)) for a in (-.9,.9) for f in (-.9,.9))
                insock=socket.contains(q)
                dd=delta(dark,lit,p.x()+i,p.y()+j)
                if oncap:cap_peak=max(cap_peak,dd)
                elif insock:peak=max(peak,dd)
                elif not insock:
                    spill=max(spill,dd)
                    if 0<=i<socket.width() and 0<=j<socket.height():concavity_spill=max(concavity_spill,dd)
                    # No illumination more than 4.4px from actual shape.
                    near=any(socket.contains(QPointF(q.x()+a,q.y()+f)) for a in range(-5,6) for f in range(-5,6) if a*a+f*f<=25)
                    if not near:far_peak=max(far_peak,dd)
        print(name,"recess",peak,"spill",spill,"concave",concavity_spill,"cap",cap_peak,"far",far_peak,flush=True)
        assert 60<=peak<=140 and 2<=spill<peak/2 and concavity_spill>=2
        assert cap_peak<=2 and far_peak<=2
        # Outside the physical socket, a corner does not press the control.
        corner=next((point(socket,x+.5,y+.5) for y in range(1,math.ceil(socket.height())-1) for x in range(1,math.ceil(socket.width())-1)
                     if not socket.contains(QPointF(x+.5,y+.5))),None)
        assert corner is not None
        count=win.property("invocations")
        QTest.mouseClick(win,Qt.LeftButton,Qt.NoModifier,corner);QTest.qWait(80)
        assert win.property("invocations")==count
        # Real center press travels four pixels, and invokes exact beam tool.
        center=point(socket,socket.width()/2,socket.height()/2)
        QTest.mouseMove(win,center);QTest.qWait(100)
        assert b.property("hovered")
        QTest.mousePress(win,Qt.LeftButton,Qt.NoModifier,center);QTest.qWait(150)
        assert b.property("pressed") and cap.y()==6
        assert b.property("moldedSeamPalette") in ("prism-open","cube-pressed")
        QTest.mouseRelease(win,Qt.LeftButton,Qt.NoModifier,center);QTest.qWait(120)
        assert win.property("invocations")==count+1 and win.property("lastTool")==kind
        assert cap.y()==2
    far_idle()
    if os.environ.get("PA_PX3_BEAN_SCREENSHOT"):
        assert grab().save(os.environ["PA_PX3_BEAN_SCREENSHOT"])
    print("PX3_BEAN_SEAM_NATIVE_PASS")
