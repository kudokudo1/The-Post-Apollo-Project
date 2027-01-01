#!/usr/bin/env python3
"""Universal Icon assignment: actual button artwork, retained independent local draft."""
import os,tempfile,sys
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QObject,QPoint,QPointF,QUrl,Qt
from PySide6.QtGui import QGuiApplication,QImage,QColor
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
    window.resize(1340,900);window.setProperty("workshopWidth",1120);window.setProperty("workshopHeight",740)
    QTest.qWait(100)
    frame=find(window,"creationStationWidgetFrame")
    click(find(window,"postApolloCreationStationButton"));click(find(frame,"creationStationMode_actions"))
    pane=find(frame,"creationStationUniversalPane")
    def u(name):return find(pane,"creationStationUniversal"+name)
    def family(name):
        item=u("Family_"+name);item.forceActiveFocus();QTest.qWait(70);click(item)
        assert pane.property("selectedFamily")==name
    def sample(item):
        QTest.qWait(120);p=item.mapToScene(QPointF(0,0));q=item.mapToScene(QPointF(item.width(),item.height()))
        return window.grabWindow().copy(round(p.x()),round(p.y()),round(q.x()-p.x()),round(q.y()-p.y()))
    def rec(f):
        value=pane.iconFor(f)
        return value.toVariant() if hasattr(value,"toVariant") else value
    def bounds(item):
        p=item.mapToScene(QPointF(0,0));q=item.mapToScene(QPointF(item.width(),item.height()))
        return p.x(),p.y(),q.x(),q.y()
    def row_choice(id):
        row=find(catalog,"creationStationIconRow_"+id)
        row.forceActiveFocus();QTest.qWait(100);click(row)
        assert browser.property("selectedId")==id
    def group(id):
        click(find(catalog,"creationStationIconGroup_"+id))
        return browser.property("selectedId")
    close=u("CloseSpecimen")
    baseline=sample(close)
    catalog=find(pane,"creationStationIconCatalog");browser=find(pane,"creationStationIconDraft")
    assert catalog.isVisible() and len(browser.property("catalog").toVariant())==277
    assert close.isVisible() and u("Workspace").isVisible() and u("ControlSquare").isVisible()
    assert not find(catalog,"creationStationIconPreviewPanel").isVisible()
    assert catalog.findChild(QObject,"creationStationIconImportPanel") is None
    import_panel=find(pane,"creationStationIconImportPanel");assert import_panel.isVisible()
    left=find(catalog,"creationStationIconListPanel");center=u("Specimen");right=u("ControlSquare")
    for width in (1120,620,440):
        window.setProperty("workshopWidth",width);QTest.qWait(140)
        assert bounds(left)[2]<bounds(center)[0]+(center.width()*(pane.property("specimenZoom")-1)/2)+1
        assert bounds(u("Reference"))[2]<bounds(right)[0]
        assert find(import_panel,"creationStationIconImport").isVisible() and u("MechanicsToggle").isVisible()
        assert bounds(right)[2]<bounds(import_panel)[0] and import_panel.width()>=118
        assert [find(import_panel,"creationStationIconImport"+suffix).property("labelText") for suffix in ("","Preview","Clear")]==["IMPORT","PREVIEW","CLEAR"]
        assert u("StateRail").isVisible() and u("Parts").isVisible()
        if width==440:
            horizontal=u("WorkspaceHorizontal")
            assert horizontal.property("scrollable")
            click(horizontal,horizontal.width()-3,horizontal.height()/2)
            assert u("Workspace").property("contentX")>0
            import_button=find(import_panel,"creationStationIconImport");import_button.forceActiveFocus();QTest.qWait(100)
            assert bounds(import_button)[2]<=bounds(u("Workspace"))[2]+1
            # Return to the catalog using its real keyboard focus reveal.
            find(catalog,"creationStationIconGroup_artwork").forceActiveFocus();QTest.qWait(100)
            assert u("Workspace").property("contentX")<5
    window.setProperty("workshopWidth",1120);QTest.qWait(140)
    assert pane.property("specimenZoom")>1.5 and close.width()==34
    assert u("Reference").property("ready")
    image=u("ReferenceImage");assert image.width()==close.width() and image.height()==close.height()
    small_before=sample(image)
    row_choice("wand")
    assert rec("close")=={"kind":"catalog","id":"wand"}
    assigned=u("AssignedIcon_close");assert assigned.property("ready") and not close.property("showLabel")
    QTest.qWait(160)
    assert sample(close)!=baseline and sample(image)!=small_before
    assert u("Workspace").isVisible() and u("ControlSquare").isVisible()
    click(close);assert pane.property("closeRequests")==1 and window.property("creationOpen")
    click(u("Dimension_plus"));assert close.width()==35 and rec("close")["id"]=="wand"
    click(u("Dimension_minus"));assert close.width()==34
    click(u("MechanicsToggle"));assert pane.property("buttonMechanicsExpanded")
    click(u("MechanicsToggle"));assert not pane.property("buttonMechanicsExpanded")
    family("size");cube=u("SizeSpecimen");assert cube.property("referenceArtworkVisible") and not rec("size")
    glyph=group("glyph");assert not rec("size")
    row_choice(glyph)
    assert rec("size")=={"kind":"catalog","id":glyph} and not cube.property("referenceArtworkVisible")
    assert u("AssignedIcon_size").property("ready")
    family("help");emoji=group("emoji");assert not rec("help");row_choice(emoji)
    assert not u("HelpSpecimen").property("referenceArtworkVisible") and u("AssignedIcon_help").property("ready")
    family("mode");art=group("artwork");row_choice(art)
    assert u("ModeSpecimen").property("customArtwork") and u("AssignedIcon_mode").property("ready")
    family("trash")
    # The native UI receives the exact verified local PNG receipt from the
    # existing reader; no real desktop file chooser in a synthetic fixture.
    sys.path.insert(0,str(ROOT/"scripts/hologram"))
    from creation_icon_picker import candidate
    image_fixture=QImage(24,24,QImage.Format_ARGB32);image_fixture.fill(QColor("#00FF00"))
    path=Path(temp)/"icon.png";assert image_fixture.save(str(path))
    receipt=candidate(str(path))
    pane.setProperty("importFamily","trash")
    assert catalog.acceptReceipt(receipt)
    assert rec("trash")["receipt"]["source"]["sha256"]==receipt["source"]["sha256"]
    QTest.qWait(180)
    assert u("AssignedIcon_trash").property("ready") and not u("TrashGlyph").isVisible()
    ref=u("ReferenceImage");QTest.qWait(150)
    im=sample(u("TrashSpecimen"));assert im.pixelColor(im.width()//2,im.height()//2).green()>180
    assert sample(ref).pixelColor(ref.width()//2,ref.height()//2).green()>180
    # A late completion after changing the button never assigns to the wrong owner.
    family("close");pane.setProperty("importFamily","trash");assert catalog.acceptReceipt(receipt)
    assert rec("close")["id"]=="wand"
    # The shared full Import panel can explicitly preview the staged PNG
    # on the currently selected button, then clear only the staged source.
    click(find(import_panel,"creationStationIconImportPreview"))
    assert rec("close")["kind"]=="png"
    QTest.qWait(160)
    im=sample(close);assert im.pixelColor(im.width()//2,im.height()//2).green()>180
    click(find(import_panel,"creationStationIconImportClear"))
    assert not browser.property("importedIcon") and rec("close")["kind"]=="png"
    group("artwork");row_choice("wand");assert rec("close")["id"]=="wand"
    family("trash")
    # Unsupported animated source does not replace existing actual art.
    animated=group("animated");row_choice(animated)
    assert not catalog.property("assignable") and rec("trash")["kind"]=="png"
    assert find(catalog,"creationStationContextualIconNotice").property("text")=="PREVIEW ONLY // MAGICK"
    family("close");assert rec("close")["id"]=="wand"
    click(u("ResetStates"));assert rec("close")["id"]=="wand" and frame.property("universalStateDirty")
    click(find(frame,"creationStationMode_palette"));click(find(frame,"creationStationMode_actions"))
    pane=find(frame,"creationStationUniversalPane");catalog=find(pane,"creationStationIconCatalog");browser=find(pane,"creationStationIconDraft")
    assert rec("close")["id"]=="wand" and rec("trash")["kind"]=="png"
    u("ClearIcon").forceActiveFocus();QTest.keyClick(window,Qt.Key_Return);QTest.qWait(100)
    assert not rec("close") and u("CloseSpecimen").property("showLabel")
    assert rec("trash")["kind"]=="png"
    family("trash");click(u("ClearIcon"));assert not rec("trash") and u("TrashGlyph").isVisible()
    family("size");click(u("ClearIcon"));assert u("SizeSpecimen").property("referenceArtworkVisible")
    family("help");click(u("ClearIcon"));assert u("HelpSpecimen").property("referenceArtworkVisible")
    family("mode");click(u("ClearIcon"));assert not u("ModeSpecimen").property("customArtwork")
    family("scrollbar");assert not catalog.isVisible() and not find(pane,"creationStationIconImportPanel").isVisible()
    assert not frame.property("universalStateDirty")
    window.close()
print("PASS: contextual catalog directly edits actual large button + native-size reference; paint/mechanics remain; independent assignment, import, restore, unsupported sources and compact scrolling")
