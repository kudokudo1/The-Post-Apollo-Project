#!/usr/bin/env python3
"""Actual grouped icon sources, real local animated visual previews and lifecycle."""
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
with tempfile.TemporaryDirectory(prefix="creation-material-lab-") as temp:
    stub=Path(temp)/"Quickshell";stub.mkdir()
    (stub/"qmldir").write_text("module Quickshell\nStub 1.0 Stub.qml\nLazyLoader 1.0 LazyLoader.qml\n")
    (stub/"Stub.qml").write_text("import QtQuick\nItem {}\n")
    (stub/"LazyLoader.qml").write_text("import QtQuick\nLoader { id: deferred; default property alias body: deferred.sourceComponent }\n")
    engine=QQmlApplicationEngine();engine.addImportPath(temp)
    engine.load(QUrl.fromLocalFile(str(ROOT/"tests/components/creation_station_mode_rail_native_harness.qml")))
    assert engine.rootObjects()
    window=engine.rootObjects()[0]
    window.resize(1340,600)
    window.setProperty("workshopHeight",450)
    QTest.qWait(100)
    def visual_find(owner,name):
        if owner.objectName()==name:return owner
        if isinstance(owner,QQuickItem):
            for child in owner.childItems():
                found=visual_find(child,name)
                if found is not None:return found
        return None
    def find(owner,name):
        item=owner.findChild(QObject,name)
        if item is None:item=visual_find(owner,name)
        assert item is not None,name
        return item
    def click(item,x=None,y=None):
        p=item.mapToScene(QPointF(item.width()/2 if x is None else x,item.height()/2 if y is None else y))
        QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,QPoint(round(p.x()),round(p.y())))
        QTest.qWait(70)
    window.resize(1340,700);window.setProperty("workshopWidth",860);window.setProperty("workshopHeight",480)
    QTest.qWait(100)
    frame=find(window,"creationStationWidgetFrame")
    click(find(window,"postApolloCreationStationButton"))
    click(find(frame,"creationStationMode_textures"))
    click(find(frame,"creationStationMagickMode_icons"))
    icon_catalog=find(frame,"creationStationIconCatalog")
    icon_draft=find(frame,"creationStationIconDraft")
    art=find(icon_catalog,"creationStationIconSpecimen")
    from PySide6.QtSvg import QSvgRenderer
    rows=icon_draft.property("catalog").toVariant()
    assert len(rows)==280 and len(set(row["id"] for row in rows))==len(rows)
    artwork=[r for r in rows if r["group"]=="artwork" and "path" in r]
    assert {r["path"] for r in artwork}=={p.relative_to(ROOT/"assets").as_posix() for p in (ROOT/"assets").rglob("*.svg") if p.name!="soul-sc10j-atlas.svg"}
    for row in artwork:
        assert QSvgRenderer(str(ROOT/"assets"/row["path"])).isValid(),row
    for row in (r for r in rows if r["group"] in ("glyph","emoji")):
        assert '"'+row["glyph"]+'"' in (ROOT/row["source"]).read_text(),row
    assert len([r for r in rows if r["group"]=="animated"])==17
    # Keep the CAVA rehearsal's three exact paint blocks tied to their source
    # without ever mounting the real Mediaplayer (which owns audio/processes).
    media=(ROOT/"modules/Mediaplayer.qml").read_text()
    cava=(ROOT/"widgets/CreationStationCavaSpecimen.qml").read_text()
    def source_block(text,needle):
        start=text.index(needle);brace=text.index("{",start);depth=0
        for i in range(brace,len(text)):
            if text[i]=="{":depth+=1
            elif text[i]=="}":
                depth-=1
                if not depth:return text[start:i+1]
        raise AssertionError(needle)
    for needle in ("    readonly property Gradient cavaVerticalGradient:",
        "    readonly property real cavaAmbientTargetHeight:",
        "        Item {\n            id: spectrum"):
        expected=source_block(media,needle)
        if "id: spectrum" in needle:
            expected=expected.replace("anchors.verticalCenter: parent.verticalCenter","anchors.centerIn: parent",1)
        assert source_block(cava,needle)==expected,needle
    assert "import Quickshell" not in cava and "Process {" not in cava

    for row in (r for r in rows if r.get("states")):
        assert all('"'+g+'"' in (ROOT/row["source"]).read_text() for g in row["states"]),row
    def sample(view):
        p=view.mapToScene(QPointF(0,0))
        return window.grabWindow().copy(round(p.x()),round(p.y()),int(view.width()),int(view.height()))
    assert art.property("previewReady")
    before=sample(art);click(find(icon_catalog,"creationStationIconRow_wand"));QTest.qWait(100)
    assert icon_draft.property("selectedId")=="wand" and art.property("previewReady") and before!=sample(art)
    for w in (860,620):
        window.setProperty("workshopWidth",w);QTest.qWait(100)
        a=find(icon_catalog,"creationStationIconListPanel");b=find(icon_catalog,"creationStationIconPreviewPanel");c=find(icon_catalog,"creationStationIconImportPanel")
        assert a.mapToScene(QPointF(a.width(),0)).x()<b.mapToScene(QPointF(0,0)).x()
        assert b.mapToScene(QPointF(b.width(),0)).x()<c.mapToScene(QPointF(0,0)).x()
        l=find(icon_catalog,"creationStationIconList");rail=find(icon_catalog,"creationStationIconScrollRail")
        assert l.mapToScene(QPointF(l.width(),0)).x()<rail.mapToScene(QPointF(0,0)).x()
        button=find(icon_catalog,"creationStationIconRow_wand")
        assert button.property("textOnly") and button.height()==24 and not button.property("bordered")
    window.setProperty("workshopWidth",860);QTest.qWait(100)
    def select_catalog(group,id):
        listing=find(icon_catalog,"creationStationIconList")
        selected=[r for r in rows if r["group"]==group]
        idx=next(i for i,r in enumerate(selected) if r["id"]==id)
        listing.setProperty("contentY",max(0,min(idx*26,int(listing.property("contentHeight")-listing.height()))))
        QTest.qWait(55)
        click(find(icon_catalog,"creationStationIconRow_"+id))
        assert icon_draft.property("selectedId")==id
    select_catalog("artwork","cpu-dock")
    assert find(icon_catalog,"creationStationIconSpecimen").property("previewReady")
    assert next(r for r in rows if r["id"]=="cpu-dock")["path"]=="icons/apollo-console.svg"
    select_catalog("artwork","cpu-dock-open")
    assert find(icon_catalog,"creationStationIconSpecimen").property("previewReady")
    assert next(r for r in rows if r["id"]=="cpu-dock-open")["path"]=="icons/apollo-console-open.svg"
    for state in ("hover","pressed"):
        select_catalog("artwork","cpu-dock-"+state)
        assert find(icon_catalog,"creationStationIconSpecimen").property("previewReady")
        assert next(r for r in rows if r["id"]=="cpu-dock-"+state)["path"]=="icons/apollo-console-"+state+".svg"
    select_catalog("artwork","app-system")
    assert find(icon_catalog,"creationStationIconSpecimen").property("previewReady")
    select_catalog("artwork","cpu-settings")
    settings_art=find(icon_catalog,"creationStationIconSpecimen")
    assert settings_art.property("previewReady")
    assert next(r for r in rows if r["id"]=="cpu-settings")["path"]=="icons/settings-board.svg"
    for id,specimen in (("art-app-bottles","Bottles"),("art-app-toolbox","Toolbox"),
        ("art-app-thermal","Thermal"),("art-app-combi","Combi"),("art-app-volume","Volume")):
        select_catalog("artwork",id)
        view=find(icon_catalog,"creationStationIconVisualSpecimen")
        assert view.property("ready") and find(view,"creationStation"+specimen+"Specimen").property("visible")
    for family in ("cloud","partly-sunny","rain","snow","haze"):
        images=[]
        for tier in (1,2,3):
            ident=f"art-weather-{family}-{tier}"
            select_catalog("artwork",ident)
            view=find(icon_catalog,"creationStationIconVisualSpecimen")
            for _ in range(30):
                if view.property("ready"):break
                QTest.qWait(30)
            assert view.property("ready"),ident
            expected=next(r["expectedCandidate"] for r in rows if r["id"]==ident)
            assert view.property("candidate")==expected,(ident,view.property("candidate"),expected)
            QTest.qWait(100);images.append(sample(view))
        assert images[0]!=images[1] and images[1]!=images[2] and images[0]!=images[2],family
    select_catalog("artwork","wand")
    clicked_art=find(icon_catalog,"creationStationIconSpecimen")
    assert clicked_art.property("previewReady")
    click(find(icon_catalog,"creationStationIconGroup_glyph"))
    assert icon_draft.property("selectedGroup")=="glyph"
    glyph=find(icon_catalog,"creationStationGlyphSpecimen")
    assert glyph.property("visible") and glyph.property("text")=="(˵✧ᴗ✧˵)"
    click(find(icon_catalog,"creationStationIconRow_app-apps"))
    assert glyph.property("text")=="-⋆♱⋆-" and icon_draft.property("selectedId")=="app-apps"
    click(find(icon_catalog,"creationStationIconGroup_emoji"))
    assert icon_draft.property("selectedGroup")=="emoji" and glyph.property("text")=="🗄"
    click(find(icon_catalog,"creationStationIconGroup_animated"))
    animation=find(icon_catalog,"creationStationAnimatedIconPreview")
    state_glyph=find(animation,"creationStationAnimatedStateGlyph")
    assert state_glyph.property("text")=="(˵✧ᴗ✧˵)" and not animation.property("running")
    click(find(animation,"creationStationIconAnimationPlay"))
    assert animation.property("running") and state_glyph.property("text")=="(˵-ᴗ-˵)"
    QTest.qWait(520)
    assert state_glyph.property("text")!="(˵-ᴗ-˵)"
    click(find(animation,"creationStationIconAnimationPlay"))
    before=animation.property("elapsed");QTest.qWait(230)
    assert not animation.property("running") and animation.property("elapsed")==before
    click(find(icon_catalog,"creationStationIconRow_animated-process"))
    assert state_glyph.property("text")=="(-_•)︻デ═一"
    process_view=find(animation,"creationStationAnimatedIconViewport")
    idle_pixels=sample(process_view)
    click(find(animation,"creationStationIconAnimationPlay"))
    assert animation.property("eventState")==1 and state_glyph.property("text")=="ദ്ദി(-_•)︻デ═一"
    thumbs_pixels=sample(process_view)
    assert thumbs_pixels!=idle_pixels,"thumbs-up must actually render before feedback"
    # The native event pulse follows hover; never wait through a full cycle
    # and accidentally accept a reversed preview. Observe each phase in order.
    for _ in range(60):
        if animation.property("eventState")!=1:break
        QTest.qWait(10)
    assert animation.property("elapsed")==420 and animation.property("eventState")==2
    assert state_glyph.property("text")=="(=ᗜ=)デ╾━ ๋࣭⭑"
    QTest.qWait(30);shot_pixels=sample(process_view)
    assert shot_pixels!=thumbs_pixels and shot_pixels!=idle_pixels
    for _ in range(60):
        if animation.property("eventState")!=2:break
        QTest.qWait(10)
    assert animation.property("elapsed")==840 and state_glyph.property("text")=="(-_•)︻デ═一"
    QTest.qWait(30);assert sample(process_view)==idle_pixels
    click(find(animation,"creationStationIconAnimationReset"))
    assert animation.property("elapsed")==0 and not animation.property("running")
    assert state_glyph.property("text")=="(-_•)︻デ═一"
    click(find(icon_catalog,"creationStationIconRow_animated-clock"))
    click(find(animation,"creationStationIconAnimationPlay"))
    before=animation.property("clockSample");QTest.qWait(1250)
    assert animation.property("clockSample")!=before
    click(find(icon_catalog,"creationStationIconRow_animated-soul"))
    view=find(animation,"creationStationAnimatedIconViewport")
    QTest.qWait(160);before=sample(view)
    click(find(animation,"creationStationIconAnimationPlay"));QTest.qWait(620)
    assert animation.property("pose")>0
    assert before!=sample(view)
    click(find(animation,"creationStationIconAnimationPlay"))
    before=sample(view);pose=animation.property("pose");QTest.qWait(220)
    assert animation.property("pose")==pose and before==sample(view)
    click(find(icon_catalog,"creationStationIconGroup_artwork"))
    assert icon_draft.property("selectedId")=="wand"
    assert visual_find(icon_catalog,"creationStationAnimatedIconPreview") is None
    click(find(icon_catalog,"creationStationIconGroup_animated"))
    animation=find(icon_catalog,"creationStationAnimatedIconPreview")
    assert icon_draft.property("selectedId")=="animated-soul" and not animation.property("running")
    # Native catalog navigation into actual source-only Network and EnergyProgress renderers.
    listing=find(icon_catalog,"creationStationIconList")
    def select_animation(id):
        group=[r for r in rows if r["group"]=="animated"]
        idx=next(i for i,r in enumerate(group) if r["id"]==id)
        listing.setProperty("contentY",max(0,min(idx*26,int(listing.property("contentHeight")-listing.height()))))
        QTest.qWait(50)
        click(find(icon_catalog,"creationStationIconRow_"+id))
        assert icon_draft.property("selectedId")==id
    select_animation("animated-close-tab")
    state_glyph=find(animation,"creationStationAnimatedStateGlyph")
    assert state_glyph.property("text")=="(-_•)デ╾━"
    click(find(animation,"creationStationIconAnimationPlay"))
    assert state_glyph.property("text")=="ദ്ദി(-_•)デ╾━"
    QTest.qWait(380);assert state_glyph.property("text")=="(=ᗜ=)デ╾━ ๋࣭⭑"
    select_animation("animated-kitty");click(find(animation,"creationStationIconAnimationPlay"))
    assert state_glyph.property("text")=="≽(^-⩊-^)≼"
    select_animation("animated-hidden");click(find(animation,"creationStationIconAnimationPlay"))
    assert state_glyph.property("text")=="|ω･`ς)"
    select_animation("animated-network")
    network=find(animation,"creationStationNetworkSpecimen")
    assert network.property("stateName")=="disconnected"
    click(find(animation,"creationStationIconAnimationPlay"))
    QTest.qWait(1100)
    assert network.property("stateName")=="low" and network.property("marks").toVariant()==["˓","🛰","˒"]
    low=sample(find(animation,"creationStationAnimatedIconViewport"))
    QTest.qWait(1000)
    assert network.property("stateName")=="strong" and len(network.property("marks").toVariant())==7
    assert low!=sample(find(animation,"creationStationAnimatedIconViewport"))
    click(find(animation,"creationStationIconAnimationPlay"))
    frozen=animation.property("elapsed");QTest.qWait(550);assert animation.property("elapsed")==frozen
    for variant in ("default","omnitrix","tron","ki-blast","flamethrower"):
        select_animation("animated-loading-"+variant)
        progress=find(animation,"creationStationProgressSpecimen")
        assert progress.property("variant")==variant and progress.property("phase")=="idle"
        click(find(animation,"creationStationIconAnimationPlay"))
        QTest.qWait(250)
        assert progress.property("phase")=="running" and progress.property("progress")>0
        click(find(animation,"creationStationIconAnimationPlay"))
        assert not progress.property("animationActive")
    select_animation("animated-hub-glint")
    hub=find(animation,"creationStationHubGlintSpecimen")
    idle=hub.property("ornamentInk")
    click(find(animation,"creationStationIconAnimationPlay"))
    assert hub.property("ornamentGlintRunning") and hub.property("ornamentGlint")>0 and hub.property("ornamentInk")!=idle
    QTest.qWait(440)
    assert not hub.property("ornamentGlintRunning") and hub.property("ornamentGlint")==0 and hub.property("ornamentInk")==idle
    for mode in ("playing","idle","open"):
        select_animation("animated-cava-"+mode)
        specimen=find(animation,"creationStationCavaSpecimen")
        assert specimen.property("appearance")==mode and specimen.property("barCount")==20
        initial=sample(find(animation,"creationStationAnimatedIconViewport"))
        click(find(animation,"creationStationIconAnimationPlay"));QTest.qWait(220)
        values=specimen.property("levels").toVariant()
        assert len(values)==20 and min(values)>=0 and max(values)<=7 and max(values)>0
        visible=sample(find(animation,"creationStationAnimatedIconViewport"))
        assert visible!=initial
        QTest.qWait(270);assert sample(find(animation,"creationStationAnimatedIconViewport"))!=visible
        click(find(animation,"creationStationIconAnimationPlay"));QTest.qWait(80)
        frozen=specimen.property("levels").toVariant()
        QTest.qWait(220);assert specimen.property("levels").toVariant()==frozen
    select_animation("animated-soul")
    click(find(animation,"creationStationIconAnimationPlay"))
    click(find(frame,"creationStationMagickMode_fonts"))
    assert visual_find(frame,"creationStationAnimatedIconPreview") is None
    click(find(frame,"creationStationMagickMode_icons"))
    assert not find(frame,"creationStationAnimatedIconPreview").property("running")
    print("PASS: 142 actual bundled SVG resources, expanded exact source glyph/emoji strings, grouped shared catalog and gutters, real Favorites/Process thumbs-up then feedback rendered sequence, shared read-only Clock and SC10J animated pixels, composed AppControl paint, actual Weather tier variants, Hub glint, synthetic CAVA, pause and hidden suspension")
