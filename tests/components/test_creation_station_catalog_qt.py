#!/usr/bin/env python3
"""Native catalog pointer/load witness backed by the exact pinned reader and H2b fixture owner."""
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QObject,QPoint,QPointF,QUrl,Qt
from PySide6.QtGui import QGuiApplication,QWheelEvent,QPointingDevice,QInputDevice
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickItem
from PySide6.QtTest import QTest
from shiboken6 import isValid

ROOT=Path(__file__).resolve().parents[2]
BRIDGE=ROOT/"scripts/hologram/creation_catalog_read.py"
OWNER=ROOT/"scripts/hologram/profile_store_candidate.py"
seed=json.loads((ROOT/"services/hologram/OriginalPalette.json").read_text())
def read_catalog(root=None):
    cmd=[sys.executable,"-B",str(BRIDGE)]
    if root is not None:cmd.extend(["--fixture-root",str(root)])
    return json.loads(subprocess.run(cmd,capture_output=True,check=True,timeout=8).stdout)

plain=read_catalog()
assert plain["userStatus"]=="unconfigured" and plain["user"]==[]
expected_ids=["dracula-oss","catppuccin-latte","catppuccin-frappe","catppuccin-macchiato","catppuccin-mocha","base16-rose-pine"]
assert [e["id"] for e in plain["bundled"]]==expected_ids
assert [len(e["swatches"]) for e in plain["bundled"]]==[12,26,26,26,26,16]

app=QGuiApplication([])
with tempfile.TemporaryDirectory(prefix="creation-catalog-") as temp:
    root=Path(temp)/"profile-fixture";root.mkdir(mode=0o700)
    def operation(value):
        return json.loads(subprocess.run([sys.executable,"-B",str(OWNER),"--fixture-root",str(root)],
            input=json.dumps(value).encode(),capture_output=True,check=True,timeout=8).stdout)
    state=operation({"operation":"initialize"})
    user_document={**seed,"palette":{**seed["palette"],"red":"#123456"}}
    state=operation({"operation":"publish","domain":"colors","id":"test-user-preset",
        "expectedRevision":None,"draft":user_document,
        "expectedGeneration":state["state"]["generation"],"expectedStateSha256":state["stateSha256"]})
    state_before=(root/"state.json").read_bytes()
    fixture=read_catalog(root)
    assert fixture["userStatus"]=="ready" and len(fixture["user"])==1
    assert fixture["user"][0]["document"]["palette"]["red"]=="#123456"
    assert fixture["user"][0]["ref"]==state["published"]
    assert (root/"state.json").read_bytes()==state_before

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
    window.setProperty("paletteCatalogJson",json.dumps(fixture))
    QTest.qWait(120)
    def find(owner,name):
        if not isValid(owner):return None
        if owner.objectName()==name:return owner
        item=owner.findChild(QObject,name)
        if item is not None and isValid(item):return item
        if isinstance(owner,QQuickItem):
            for child in owner.childItems():
                result=find(child,name)
                if result is not None:return result
        return None
    def required(owner,name):
        item=find(owner,name)
        assert item is not None,name
        return item
    def click(item,x=None,y=None):
        p=item.mapToScene(QPointF(item.width()/2 if x is None else x,item.height()/2 if y is None else y))
        QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,QPoint(round(p.x()),round(p.y())))
        QTest.qWait(100)
    touchpad=QPointingDevice("fixture touchpad",4321,QInputDevice.DeviceType.TouchPad,
        QPointingDevice.PointerType.Finger,QInputDevice.Capability.Position|QInputDevice.Capability.Scroll,2,0)
    def wheel(item,angle=QPoint(),pixel=QPoint(),x=None,y=None):
        p=item.mapToScene(QPointF(item.width()/2 if x is None else x,item.height()/2 if y is None else y))
        event=QWheelEvent(p,p,pixel,angle,Qt.NoButton,Qt.NoModifier,Qt.ScrollUpdate,False,
            Qt.MouseEventSynthesizedBySystem if not pixel.isNull() else Qt.MouseEventNotSynthesized,
            touchpad if not pixel.isNull() else QPointingDevice.primaryPointingDevice())
        QGuiApplication.sendEvent(window,event)
        QTest.qWait(100)
    def val(item,key):
        value=item.property(key)
        return value.toVariant() if hasattr(value,"toVariant") else value
    click(required(window,"postApolloCreationStationButton"))
    frame=required(window,"creationStationWidgetFrame")
    draft=required(frame,"creationStationPaletteDraft")
    pane=required(frame,"creationStationPalettePane")
    rail=required(pane,"creationStationSwatchRail")
    catalog=required(pane,"creationStationCatalog")
    assert abs(rail.width()-pane.width())<.1
    assert rail.mapToScene(QPointF(0,0)).y()>catalog.mapToScene(QPointF(0,catalog.height())).y()
    def select_entry(key,load=True):
        listing=required(pane,"creationStationCatalogList")
        index=next(i for i,e in enumerate(val(draft,"catalogEntries")) if e["key"]==key)
        listing.positionViewAtIndex(index,4);QTest.qWait(70)
        click(required(pane,"creationStationCatalogEntry_"+key))
        assert draft.property("catalogTargetKey")==key
        if load:assert draft.property("selectedCatalogKey")==key
    assert [e["key"] for e in val(draft,"catalogEntries")]==["original"]+["bundled:"+i for i in expected_ids]+["user:test-user-preset"], [e["key"] for e in val(draft,"catalogEntries")]
    select_entry("bundled:dracula-oss")
    assert draft.property("selectedCatalogKey")=="bundled:dracula-oss"
    assert draft.property("selectedHex")=="#282A36"
    assert [s["label"] for s in val(draft,"customSwatches")]==[s["name"] for s in fixture["bundled"][0]["swatches"]]
    assert [s["hex"] for s in val(draft,"customSwatches")]==[s["hex"] for s in fixture["bundled"][0]["swatches"]]
    assert val(draft,"document")["palette"]==seed["palette"]
    assert val(draft,"swatchNames")==[s["id"] for s in val(draft,"customSwatches")]
    assert len(val(draft,"swatchNames"))==12
    assert find(pane,"creationStationSwatch_red") is None
    assert val(draft,"sourceReceipt")["entrySha256"]==fixture["bundled"][0]["entrySha256"]
    assert not draft.property("draftDirty")
    select_entry("bundled:catppuccin-latte")
    assert draft.property("selectedCatalogKey")=="bundled:catppuccin-latte"
    assert len(val(draft,"customSwatches"))==26 and len(val(draft,"swatchNames"))==26
    # Long actual source palette: wheel over swatches, trackpad horizontal
    # pixels, and mouse drag traverse overflow, while the +/− never move.
    scroll=required(pane,"creationStationSwatchScroll")
    bar=required(pane,"creationStationSwatchScrollbar")
    plus=required(pane,"creationStationAddSwatch")
    minus=required(pane,"creationStationRemoveSwatch")
    assert bar.property("visible") and scroll.property("contentWidth")>scroll.width()
    assert bar.y()+bar.height()<=1
    plus_x=plus.mapToScene(QPointF(0,0)).x();minus_x=minus.mapToScene(QPointF(0,0)).x()
    scroll.setProperty("contentX",0)
    wheel(scroll,angle=QPoint(0,-120),x=25,y=9)
    after=scroll.property("contentX")
    assert after>0,after
    wheel(scroll,angle=QPoint(-120,0),pixel=QPoint(-75,0),x=25,y=9)
    assert abs(scroll.property("contentX")-after-75)<1
    after=scroll.property("contentX")
    wheel(scroll,angle=QPoint(0,120),x=25,y=9)
    assert scroll.property("contentX")<after
    before=scroll.property("contentX")
    before_selection=draft.property("selectedRole")
    p=scroll.mapToScene(QPointF(220,9)); q=scroll.mapToScene(QPointF(70,9))
    QTest.mousePress(window,Qt.LeftButton,Qt.NoModifier,QPoint(round(p.x()),round(p.y())))
    for n in range(1,5):
        QTest.mouseMove(window,QPoint(round(p.x()+(q.x()-p.x())*n/4),round(p.y())),35)
    QTest.mouseRelease(window,Qt.LeftButton,Qt.NoModifier,QPoint(round(q.x()),round(q.y())))
    QTest.qWait(100)
    assert scroll.property("contentX")>before
    assert draft.property("selectedRole")==before_selection
    # Wheel/drag did not steal ordinary click ownership.
    scroll.setProperty("contentX",0);QTest.qWait(70)
    click(scroll,75,9)
    assert draft.property("selectedRole")=="source-1"
    assert plus.mapToScene(QPointF(0,0)).x()==plus_x and minus.mapToScene(QPointF(0,0)).x()==minus_x
    assert draft.property("selectedCatalogKey")=="bundled:catppuccin-latte"
    # Compact catalog is independently vertically scrollable over row buttons.
    window.setProperty("workshopHeight",240);QTest.qWait(100)
    catalog_list=required(pane,"creationStationCatalogList")
    catalog_bar=required(pane,"creationStationPaletteCatalogScrollbar")
    def verify_catalog_gutter(require_scrollable=True):
        view_top=catalog_list.mapToScene(QPointF(0,0));view_end=catalog_list.mapToScene(QPointF(catalog_list.width(),catalog_list.height()))
        bar_top=catalog_bar.mapToScene(QPointF(0,0));bar_end=catalog_bar.mapToScene(QPointF(catalog_bar.width(),catalog_bar.height()))
        if require_scrollable:assert catalog_bar.property("scrollable") and catalog_bar.property("visible")
        assert bar_top.x()-view_end.x()>=2.9,("catalog hit overlay",view_end,bar_top)
        assert abs(bar_top.y()-view_top.y())<.5 and abs(bar_end.y()-view_end.y())<.5,("track extent",view_top,view_end,bar_top,bar_end)
        assert bar_end.x()<=catalog.mapToScene(QPointF(catalog.width(),0)).x()+.1
        swatch_bar=required(pane,"creationStationSwatchScrollbar")
        if swatch_bar.property("visible"):
            assert swatch_bar.mapToScene(QPointF(0,swatch_bar.height())).y()<=scroll.mapToScene(QPointF(0,0)).y()+.1
    verify_catalog_gutter()
    catalog_list.setProperty("contentY",0)
    wheel(catalog_list,angle=QPoint(0,-120),x=35,y=12)
    assert catalog_list.property("contentY")>0
    # A real track hit at the last pixel must reach the final row without
    # accidentally activating an overlapping catalog option. The row's
    # rightmost interior remains clickable directly beside the gutter.
    selected_before=draft.property("catalogTargetKey");source_before=draft.property("selectedCatalogKey")
    click(catalog_bar,catalog_bar.width()/2,catalog_bar.height()-1)
    assert catalog_list.property("contentY")>=catalog_list.property("originY")+catalog_list.property("contentHeight")-catalog_list.height()-1
    assert draft.property("catalogTargetKey")==selected_before and draft.property("selectedCatalogKey")==source_before
    last=required(pane,"creationStationCatalogEntry_user:test-user-preset")
    click(last,last.width()-4,last.height()/2)
    assert draft.property("catalogTargetKey")=="user:test-user-preset" and draft.property("selectedCatalogKey")=="user:test-user-preset"
    # PySide cannot convert the QQuickLoader* alias directly; the actual
    # handle is the unique direct visual Loader of this shared rail.
    handles=[item for item in catalog_bar.childItems() if item.inherits("QQuickLoader")]
    assert len(handles)==1
    handle=handles[0]
    assert handle is not None and handle.mapToScene(QPointF(0,0)).x()>=catalog_bar.mapToScene(QPointF(0,0)).x()-.5
    assert handle.mapToScene(QPointF(handle.width(),handle.height())).x()<=catalog_bar.mapToScene(QPointF(catalog_bar.width(),0)).x()+.5
    begin=handle.mapToScene(QPointF(handle.width()/2,handle.height()/2));end=catalog_bar.mapToScene(QPointF(catalog_bar.width()/2,1))
    QTest.mousePress(window,Qt.LeftButton,Qt.NoModifier,QPoint(round(begin.x()),round(begin.y())))
    QTest.mouseMove(window,QPoint(round(end.x()),round(end.y())),60)
    QTest.mouseRelease(window,Qt.LeftButton,Qt.NoModifier,QPoint(round(end.x()),round(end.y())))
    QTest.qWait(80)
    assert catalog_list.property("contentY")<=catalog_list.property("originY")+1
    assert draft.property("catalogTargetKey")=="user:test-user-preset"
    window.setProperty("workshopHeight",450);QTest.qWait(100)
    verify_catalog_gutter(False)
    catalog_list.setProperty("contentY",0);QTest.qWait(100)
    select_entry("original")
    assert val(draft,"customSwatches")==[] and draft.property("selectedCatalogKey")=="original"
    assert len(val(draft,"swatchNames"))==13 and find(pane,"creationStationSwatch_red") is not None
    # Latest actual user document is an editable draft, retaining its exact
    # source receipt; a declined switch must not discard any draft edits.
    select_entry("user:test-user-preset")
    assert draft.property("selectedCatalogKey")=="user:test-user-preset"
    assert draft.property("selectedRole")=="red" and draft.property("selectedHex")=="#123456"
    assert val(draft,"sourceReceipt")==state["published"]
    # Explicit Add does not load the chosen catalog row or map semantic colors.
    original=val(draft,"document"); click(required(pane,"creationStationPaletteCatalogAdd"))
    select_entry("bundled:dracula-oss",False)
    assert val(draft,"document")==original and draft.property("selectedCatalogKey")=="user:test-user-preset"
    assert not draft.property("hasSessionCatalogDraft") and all(e["kind"]!="draft" for e in val(draft,"catalogEntries"))
    added=val(draft,"customSwatches")
    assert len(added)==12 and [a["hex"] for a in added]==[s["hex"] for s in fixture["bundled"][0]["swatches"]]
    assert added[0]["origin"]["entrySha256"]==fixture["bundled"][0]["entrySha256"]
    assert val(draft,"document")==original and draft.property("draftDirty")
    assert draft.undoEdit() and not val(draft,"customSwatches") and draft.redoEdit() and val(draft,"customSwatches")==added
    click(required(pane,"creationStationPaletteCatalogDiscard"))
    assert val(draft,"document")==original and not val(draft,"customSwatches") and not draft.property("canUndoEdit")
    click(required(pane,"creationStationPaletteCatalogNew"))
    assert draft.property("sourceName")=="New Palette" and draft.property("draftDirty") and val(draft,"document")["palette"]==seed["palette"]
    row=required(pane,"creationStationCatalogEntry_draft:new-palette")
    listing=required(pane,"creationStationCatalogList")
    assert row.property("selected") and draft.property("catalogTargetKey")=="draft:new-palette"
    assert row.mapToScene(QPointF(0,0)).y()>=listing.mapToScene(QPointF(0,0)).y()-1
    assert row.mapToScene(QPointF(0,row.height())).y()<=listing.mapToScene(QPointF(0,listing.height())).y()+1
    assert not required(pane,"creationStationPaletteCatalogAdd").isEnabled() and not required(pane,"creationStationPaletteCatalogLoad").isEnabled()
    click(required(pane,"creationStationPaletteCatalogDiscard"))
    assert val(draft,"document")==original and draft.property("selectedCatalogKey")=="user:test-user-preset"
    assert not draft.property("hasSessionCatalogDraft") and all(e["kind"]!="draft" for e in val(draft,"catalogEntries"))
    assert draft.editHsv(.2,.7,.8)
    edited=val(draft,"document")
    assert edited["palette"]["red"]!="#123456" and draft.property("draftDirty")
    select_entry("original",False)
    assert not required(pane,"creationStationPaletteCatalogLoad").isEnabled() and not draft.loadCatalogTarget()
    assert draft.property("selectedCatalogKey")=="user:test-user-preset" and val(draft,"document")==edited
    assert "SWITCH REFUSED" in draft.property("catalogNotice")
    click(required(frame,"creationStationMode_actions"))
    click(required(frame,"creationStationMode_palette"))
    assert val(draft,"document")==edited
    click(required(frame,"managedHeaderClose"))
    click(required(window,"postApolloCreationStationButton"))
    assert val(draft,"document")==edited
    assert (root/"state.json").read_bytes()==state_before
    window.close()
    # A fresh independent draft can edit exact upstream swatches, preserving
    # their names, receipts and unchanged inherited semantic role values.
    engine2=QQmlApplicationEngine();engine2.addImportPath(temp)
    engine2.load(QUrl.fromLocalFile(str(ROOT/"tests/components/creation_station_mode_rail_native_harness.qml")))
    window=engine2.rootObjects()[0]
    window.resize(1340,600)
    window.setProperty("workshopHeight",450)
    window.setProperty("paletteCatalogJson",json.dumps(plain))
    QTest.qWait(120)
    click(required(window,"postApolloCreationStationButton"))
    frame=required(window,"creationStationWidgetFrame")
    pane=required(frame,"creationStationPalettePane")
    draft=required(frame,"creationStationPaletteDraft")
    select_entry("bundled:dracula-oss")
    pane=required(frame,"creationStationPalettePane")
    click(required(pane,"creationStationAddSwatch"))
    assert len(val(draft,"swatchNames"))==13 and draft.property("selectedRole")=="custom-1"
    click(required(pane,"creationStationRemoveSwatch"))
    assert len(val(draft,"swatchNames"))==12
    first_scroll=required(pane,"creationStationSwatchScroll")
    first_scroll.setProperty("contentX",0);QTest.qWait(70)
    click(first_scroll,20,9)
    assert draft.editHsv(.6,.7,.8)
    assert draft.property("draftDirty") and draft.property("selectedHex")!="#282A36"
    edited_source=val(draft,"customSwatches")
    assert edited_source[0]["label"]=="Background"
    assert val(draft,"document")["palette"]==seed["palette"]
    select_entry("bundled:catppuccin-latte",False)
    assert not required(pane,"creationStationPaletteCatalogLoad").isEnabled() and not draft.loadCatalogTarget()
    assert val(draft,"customSwatches")==edited_source
    assert draft.property("selectedCatalogKey")=="bundled:dracula-oss"
    assert "SWITCH REFUSED" in draft.property("catalogNotice")
    window.close()
print("PASS: exact source-only swatches, native wheel/touchpad pixels/drag and normal click, fixed +/- and catalog scrolling, real read-only user fixture, dirty draft refusal and continuity")
