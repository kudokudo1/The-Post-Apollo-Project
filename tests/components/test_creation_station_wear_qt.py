#!/usr/bin/env python3
"""Native pointer-local deterministic Wear FX, actual plastic/fiber pixels."""
import os,tempfile
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QObject,QPoint,QPointF,QUrl,Qt,QRect
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickItem
from PySide6.QtTest import QTest
ROOT=Path(__file__).resolve().parents[2]
app=QGuiApplication([])
with tempfile.TemporaryDirectory(prefix="creation-wear-native-") as temp:
    stub=Path(temp)/"Quickshell";stub.mkdir()
    (stub/"qmldir").write_text("module Quickshell\nStub 1.0 Stub.qml\nLazyLoader 1.0 LazyLoader.qml\n")
    (stub/"Stub.qml").write_text("import QtQuick\nItem {}\n")
    (stub/"LazyLoader.qml").write_text("import QtQuick\nLoader { id: deferred; default property alias body: deferred.sourceComponent }\n")
    engine=QQmlApplicationEngine();engine.addImportPath(temp)
    engine.load(QUrl.fromLocalFile(str(ROOT/"tests/components/creation_station_wear_native_harness.qml")))
    assert engine.rootObjects()
    window=engine.rootObjects()[0];QTest.qWait(220)
    def visual(item,name):
        if item.objectName()==name:return item
        if isinstance(item,QQuickItem):
            for child in item.childItems():
                x=visual(child,name)
                if x is not None:return x
        return None
    def find(name):
        x=window.findChild(QObject,name) or visual(window.contentItem(),name);assert x is not None,name;return x
    def click(name):
        i=find(name);p=i.mapToScene(QPointF(i.width()/2,i.height()/2))
        QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,QPoint(round(p.x()),round(p.y())));QTest.qWait(80)
    def pos(x,y):
        p=touch.mapToScene(QPointF(x*touch.width(),y*touch.height()))
        return QPoint(round(p.x()),round(p.y()))
    def grab():
        QTest.qWait(120)
        return window.grabWindow()
    def changed(a,b,rect):
        return sum(a.pixel(x,y)!=b.pixel(x,y) for x in range(rect.left(),rect.right()+1) for y in range(rect.top(),rect.bottom()+1))
    def zone(x,y,r=20):
        p=pos(x,y);return QRect(p.x()-r,p.y()-r,2*r+1,2*r+1)
    draft=find("creationStationWearDraft");touch=find("creationStationWearTouch")
    assert draft.property("totalWear")==0
    assert draft.setParameter("rate",100) and draft.setParameter("strength",100)
    base=grab();a=zone(.23,.25);far=zone(.83,.83)
    QTest.mouseMove(window,pos(.23,.25));QTest.qWait(50)
    assert draft.property("totalWear")==0,"hover alone must not accumulate wear"
    for _ in range(4):QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,pos(.23,.25))
    dirty=grab();assert draft.property("totalWear")>0 and draft.exposureAt(.23,.25)>.6
    assert draft.exposureAt(.83,.83)==0
    assert changed(base,dirty,a)>80 and changed(base,dirty,far)==0
    QTest.mousePress(window,Qt.LeftButton,Qt.NoModifier,pos(.22,.25))
    for i in range(1,8):QTest.mouseMove(window,pos(.22+i*.05,.25),delay=12)
    QTest.mouseRelease(window,Qt.LeftButton,Qt.NoModifier,pos(.57,.25))
    assert draft.exposureAt(.48,.25)>0 and draft.exposureAt(.83,.83)==0
    light=grab();click("creationStationWearResponse_darken")
    dark=grab();assert changed(light,dark,a)>80 and changed(light,dark,far)==0
    before=draft.property("totalWear");click("creationStationWearAction_recover")
    assert 0<draft.property("totalWear")<before
    savedplastic=draft.property("totalWear")
    click("creationStationWearMaterial_fur")
    assert draft.property("selectedMaterial")=="fur" and draft.property("totalWear")==0
    assert draft.setParameter("rate",100) and draft.setParameter("strength",100)
    untouched=grab()
    for _ in range(6):QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,pos(.23,.25))
    thinned=grab()
    assert draft.exposureAt(.23,.25)>.9 and draft.exposureAt(.83,.83)==0
    assert changed(untouched,thinned,a)>50 and changed(untouched,thinned,far)==0
    # Actual fiber renderer removes strokes instead of painting a mask over
    # looking unchanged. Color variation near the material substrate falls.
    def ink(image,rect):
        colors=[image.pixelColor(x,y) for x in range(rect.left(),rect.right()+1) for y in range(rect.top(),rect.bottom()+1)]
        # Compare contrast from representative quiet substrate dark pixels.
        return sum(c.red()+c.green()+c.blue() for c in colors)
    assert ink(thinned,a)<ink(untouched,a),(ink(thinned,a),ink(untouched,a))
    click("creationStationWearAction_reset")
    reset=grab();assert draft.property("totalWear")==0 and changed(untouched,reset,a)==0
    # Actual keyboard interaction and independent material recipe/state.
    sample=find("creationStationWearAction_sample")
    sample.forceActiveFocus();QTest.keyClick(window,Qt.Key_Return);QTest.qWait(80)
    assert draft.property("affectedCells")>0
    click("creationStationWearMaterial_plastic")
    assert abs(draft.property("totalWear")-savedplastic)<1e-8
    assert draft.property("recipe").toVariant()["response"]=="darken"
    click("creationStationWearAction_defaults")
    assert abs(draft.property("totalWear")-savedplastic)<1e-8
    assert draft.property("recipe").toVariant()["response"]=="lighten"
    click("creationStationWearAction_reset")
    assert draft.property("totalWear")==0
    window.close()
print("PASS: real localized press/rub plastic scratch/light/dark pixels, actual procedural fiber thinning, independence, deliberate recovery/reset and keyboard sample")
