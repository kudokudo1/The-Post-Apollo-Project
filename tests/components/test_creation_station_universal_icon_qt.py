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
        QTest.qWait(120);p=item.mapToScene(QPointF(0,0))
        return window.grabWindow().copy(round(p.x()),round(p.y()),int(item.width()),int(item.height()))
    def rec(f):
        value=pane.iconFor(f)
        return value.toVariant() if hasattr(value,"toVariant") else value
    close=u("CloseSpecimen")
    baseline=sample(close)
    click(u("Icons"))
    catalog=find(pane,"creationStationIconCatalog");browser=find(pane,"creationStationIconDraft")
    assert catalog.isVisible() and len(browser.property("catalog").toVariant())==273
    assert u("CloseSpecimen").isVisible() and not u("Workspace").isVisible()
    left=find(catalog,"creationStationIconListPanel");center=find(catalog,"creationStationIconPreviewPanel");right=find(catalog,"creationStationIconImportPanel")
    for width in (1120,620,440):
        window.setProperty("workshopWidth",width);QTest.qWait(100)
        assert left.mapToScene(QPointF(left.width(),0)).x()<center.mapToScene(QPointF(0,0)).x()<right.mapToScene(QPointF(0,0)).x()
        assert find(catalog,"creationStationIconAssignmentControls").isVisible()
    window.setProperty("workshopWidth",1120);QTest.qWait(90)
    row=find(catalog,"creationStationIconRow_wand");row.forceActiveFocus();QTest.qWait(70);click(row)
    assert browser.property("selectedId")=="wand" and not rec("close")
    click(u("AssignIcon"))
    assert rec("close")=={"kind":"catalog","id":"wand"}
    assigned=u("AssignedIcon_close");assert assigned.property("ready") and not close.property("showLabel")
    assert sample(close)!=baseline
    click(close);assert pane.property("closeRequests")==1 and window.property("creationOpen")
    family("size");cube=u("SizeSpecimen");assert cube.property("referenceArtworkVisible") and not rec("size")
    click(find(catalog,"creationStationIconGroup_glyph"));click(u("AssignIcon"))
    assert rec("size")["kind"]=="catalog" and not cube.property("referenceArtworkVisible")
    assert u("AssignedIcon_size").property("ready")
    family("help");click(find(catalog,"creationStationIconGroup_emoji"));click(u("AssignIcon"))
    assert not u("HelpSpecimen").property("referenceArtworkVisible") and u("AssignedIcon_help").property("ready")
    family("mode");click(find(catalog,"creationStationIconGroup_artwork"));click(u("AssignIcon"))
    assert u("ModeSpecimen").property("customArtwork") and u("AssignedIcon_mode").property("ready")
    family("trash")
    # Reuse actual bounded PNG receipt owner, not a fabricated path or data URL.
    sys.path.insert(0,str(ROOT/"scripts/hologram"))
    from creation_icon_picker import candidate
    image=QImage(24,24,QImage.Format_ARGB32);image.fill(QColor("#00FF00"))
    path=Path(temp)/"icon.png";assert image.save(str(path))
    receipt=candidate(str(path))
    assert browser.acceptImport(receipt)
    click(u("AssignIcon"));assert rec("trash")["receipt"]["source"]["sha256"]==receipt["source"]["sha256"]
    assert u("AssignedIcon_trash").property("ready") and not u("TrashGlyph").isVisible()
    assert sample(u("TrashSpecimen")).pixelColor(25,25).green()>180
    # Animation remains previewable but cannot silently become a static substitute.
    click(find(catalog,"creationStationIconGroup_animated"));assert not u("AssignIcon").isEnabled()
    assert not pane.assignIcon() and rec("trash")["kind"]=="png"
    family("close");assert rec("close")["id"]=="wand"
    click(u("Icons"));assert u("Workspace").isVisible() and u("AssignedIcon_close").property("ready")
    click(u("ResetStates"));assert rec("close")["id"]=="wand" and frame.property("universalStateDirty")
    click(find(frame,"creationStationMode_palette"));click(find(frame,"creationStationMode_actions"))
    pane=find(frame,"creationStationUniversalPane")
    assert rec("close")["id"]=="wand" and rec("trash")["kind"]=="png"
    click(u("Icons"))
    u("ClearIcon").forceActiveFocus();QTest.keyClick(window,Qt.Key_Return);QTest.qWait(80)
    assert not rec("close") and u("CloseSpecimen").property("showLabel")
    assert rec("trash")["kind"]=="png"
    family("trash");click(u("ClearIcon"));assert not rec("trash") and u("TrashGlyph").isVisible()
    family("size");click(u("ClearIcon"));assert u("SizeSpecimen").property("referenceArtworkVisible")
    family("help");click(u("ClearIcon"));assert u("HelpSpecimen").property("referenceArtworkVisible")
    family("mode");click(u("ClearIcon"));assert not u("ModeSpecimen").property("customArtwork")
    family("scrollbar");assert not u("Icons").isEnabled() and not pane.property("iconAssignmentOpen")
    assert not frame.property("universalStateDirty")
    window.close()
print("PASS: existing catalog and isolated PNG receipt, actual five Universal button artwork, pointer assignment and local action, session retention, independent clear and compact layout")
