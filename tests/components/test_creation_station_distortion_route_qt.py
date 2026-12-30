#!/usr/bin/env python3
"""Direct Magick Distortion: actual shared studio, pixels, owner and controls."""
import os,tempfile
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QObject,QPoint,QPointF,QUrl,Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickItem,QQuickWindow
from PySide6.QtTest import QTest

ROOT=Path(__file__).resolve().parents[2]
app=QGuiApplication([])
with tempfile.TemporaryDirectory(prefix="creation-distortion-route-") as temp:
    stub=Path(temp)/"Quickshell";stub.mkdir()
    (stub/"qmldir").write_text("module Quickshell\nStub 1.0 Stub.qml\nLazyLoader 1.0 LazyLoader.qml\n")
    (stub/"Stub.qml").write_text("import QtQuick\nItem {}\n")
    (stub/"LazyLoader.qml").write_text("import QtQuick\nLoader { id: deferred; default property alias body: deferred.sourceComponent }\n")
    engine=QQmlApplicationEngine();engine.addImportPath(temp)
    engine.load(QUrl.fromLocalFile(str(ROOT/"tests/components/creation_station_mode_rail_native_harness.qml")))
    assert engine.rootObjects()
    window=engine.rootObjects()[0];window.resize(1340,900)
    window.setProperty("workshopWidth",1120);window.setProperty("workshopHeight",740)
    QTest.qWait(150)
    def visual(owner,name):
        if owner.objectName()==name:return owner
        if isinstance(owner,QQuickItem):
            for child in owner.childItems():
                r=visual(child,name)
                if r is not None:return r
        return None
    def find(owner,name,required=True):
        item=owner.findChild(QObject,name) or visual(owner,name)
        if required:assert item is not None,name
        return item
    def click(item,x=None,y=None):
        p=item.mapToScene(QPointF(item.width()/2 if x is None else x,item.height()/2 if y is None else y))
        QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,QPoint(round(p.x()),round(p.y())))
        QTest.qWait(100)
    def ready(name):
        for _ in range(30):
            item=find(frame,name,False)
            if item is not None and item.property("ready"):return item
            QTest.qWait(50)
        raise AssertionError(name)
    frame=find(window,"creationStationWidgetFrame")
    click(find(window,"postApolloCreationStationButton"))
    click(find(frame,"creationStationMode_textures"));click(find(frame,"creationStationMagickMode_effects"))
    category=find(frame,"creationStationEffectMode_distortion")
    category.forceActiveFocus();QTest.qWait(80);click(category)
    pane=find(frame,"creationStationMagickEffectsSections")
    studio=find(frame,"creationStationEffectsStudio")
    draft=find(frame,"creationStationEffectsDraft")
    animation=find(frame,"creationStationAnimationDraft")
    def e(name):return find(studio,"creationStationEffects"+name)
    def recipe():return draft.property("recipe").toVariant()
    assert frame.property("selectedEffectModeId")=="distortion"
    assert pane.property("effectsStudioActive") and pane.property("selectedSourceId")=="effects-studio"
    assert pane.property("undoOwner")==draft and draft.property("selectedEffect")=="distortion"
    assert recipe()["version"]==2 and not draft.property("dirty")
    assert find(pane,"creationStationEffectsSave").isVisible()
    assert find(pane,"creationStationFxSource_effects-studio").property("labelText")=="Distortion Studio"
    # Local clock exists already; explicit Sync reuses the same Animation owner.
    click(e("Enabled"));assert recipe()["version"]==3 and recipe()["distortion"]["enabled"]
    click(e("Sync"))
    assert draft.property("synchronizedClock") and draft.property("animationClock")==animation
    click(e("Scrub"),e("Scrub").width()*.42)
    assert abs(draft.property("previewTime")-animation.property("elapsedMs"))<1
    assert 100<draft.property("previewTime")<850
    def actor_image():
        QTest.qWait(130);actor=e("Actor")
        p=actor.mapToScene(QPointF(0,0));q=actor.mapToScene(QPointF(actor.width(),actor.height()))
        return window.grabWindow().copy(round(p.x()),round(p.y()),max(1,round(q.x()-p.x())),max(1,round(q.y()-p.y())))
    frames=[]
    for kind,label in (("glitch","STATIC"),("ripple","RIPPLE"),("twist","BLACK HOLE"),("burst","BURST"),("manifest","MANIFEST")):
        control=e("Kind_"+kind)
        assert control.property("labelText")==label
        click(control)
        assert recipe()["distortion"]["kind"]==kind
        warp=ready("creationStationEffectsDistortion")
        assert warp.property("active") and warp.property("elapsedMs")==draft.property("distortionElapsed")
        frames.append(actor_image())
    assert all(a!=b for a,b in zip(frames,frames[1:]))
    before=recipe()["distortion"]["strength"]
    click(e("Parameter_strength"),e("Parameter_strength").width()*.85)
    after=recipe()["distortion"]["strength"]
    assert after!=before and draft.property("canUndoEdit")
    click(find(pane,"creationStationFxHistoryUndo"));assert recipe()["distortion"]["strength"]==before
    click(find(pane,"creationStationFxHistoryRedo"));assert recipe()["distortion"]["strength"]==after
    click(e("DistortionEase_out"));assert recipe()["distortion"]["easing"]=="out"
    document=draft.property("currentDocument").toVariant()
    assert document["recipe"]["distortion"]["kind"]=="manifest"
    assert document["recipe"]["motion"]["recipe"]==animation.property("recipe").toVariant()
    # Same shared owner can edit other effects, then return to its direct route.
    click(e("Layer_glow"))
    assert draft.property("selectedEffect")=="glow"
    click(e("Layer_distortion"))
    assert draft.property("selectedEffect")=="distortion"
    click(e("Start"));click(e("Play"));QTest.qWait(120)
    assert draft.property("playing") and animation.property("playing")
    click(e("Play"));assert not draft.property("playing") and not animation.property("playing")
    click(find(frame,"creationStationEffectMode_glow"))
    category=find(frame,"creationStationEffectMode_distortion")
    category.forceActiveFocus();QTest.qWait(60);click(category)
    assert find(frame,"creationStationEffectsDraft")==draft and find(frame,"creationStationAnimationDraft")==animation
    studio=find(frame,"creationStationEffectsStudio")
    assert draft.property("selectedEffect")=="distortion" and draft.property("currentDocument").toVariant()==document
    # Compact native scrolling exposes the real route rather than changing it.
    window.setProperty("workshopWidth",440);window.setProperty("workshopHeight",340);QTest.qWait(150)
    rail=find(frame,"creationStationEffectModeRail")
    category=find(frame,"creationStationEffectMode_distortion")
    category.forceActiveFocus();QTest.qWait(90)
    assert 0<=category.mapToItem(rail,QPointF(0,0)).x() and category.mapToItem(rail,QPointF(category.width(),0)).x()<=rail.width()+.1
    work=find(pane,"creationStationFxWorkspace")
    horiz=find(pane,"creationStationAnimationHorizontalScrollbar");vert=find(pane,"creationStationAnimationVerticalScrollbar")
    assert horiz.property("scrollable") and vert.property("scrollable")
    click(horiz,horiz.width()-3,horiz.height()/2);assert work.property("contentX")>0
    click(vert,vert.width()/2,vert.height()-3);assert work.property("contentY")>0
    assert draft.property("currentDocument").toVariant()==document
    window.setProperty("workshopWidth",1120);window.setProperty("workshopHeight",740);QTest.qWait(180)
    click(e("Reset"));assert draft.property("selectedEffect")=="distortion" and recipe()["version"]==2
    assert find(frame,"creationStationEffectsDistortion",False) is None
    window.close()
print("DISTORTION_ROUTE_NATIVE_PASS direct five actual warps, shared clock/history, composition readback, compact scrolling, same owner reset")
