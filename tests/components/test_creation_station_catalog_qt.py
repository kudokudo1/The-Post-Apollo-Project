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
from PySide6.QtGui import QGuiApplication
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
    before=(root/"state.json").read_bytes()
    fixture=read_catalog(root)
    assert fixture["userStatus"]=="ready" and len(fixture["user"])==1
    assert fixture["user"][0]["document"]["palette"]["red"]=="#123456"
    assert fixture["user"][0]["ref"]==state["published"]
    assert (root/"state.json").read_bytes()==before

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
    def click(item):
        p=item.mapToScene(QPointF(item.width()/2,item.height()/2))
        QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,QPoint(round(p.x()),round(p.y())))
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
    assert [e["key"] for e in val(draft,"catalogEntries")]==["original"]+["bundled:"+i for i in expected_ids]+["user:test-user-preset"], [e["key"] for e in val(draft,"catalogEntries")]
    click(required(pane,"creationStationCatalogEntry_bundled:dracula-oss"))
    assert draft.property("selectedCatalogKey")=="bundled:dracula-oss"
    assert draft.property("selectedHex")=="#282A36"
    assert [s["label"] for s in val(draft,"customSwatches")]==[s["name"] for s in fixture["bundled"][0]["swatches"]]
    assert [s["hex"] for s in val(draft,"customSwatches")]==[s["hex"] for s in fixture["bundled"][0]["swatches"]]
    assert val(draft,"document")["palette"]==seed["palette"]
    assert val(draft,"sourceReceipt")["entrySha256"]==fixture["bundled"][0]["entrySha256"]
    assert not draft.property("draftDirty")
    click(required(pane,"creationStationCatalogEntry_bundled:catppuccin-latte"))
    assert draft.property("selectedCatalogKey")=="bundled:catppuccin-latte"
    assert len(val(draft,"customSwatches"))==26
    click(required(pane,"creationStationCatalogEntry_original"))
    assert val(draft,"customSwatches")==[] and draft.property("selectedCatalogKey")=="original"
    # Latest actual user document is an editable draft, retaining its exact
    # source receipt; a declined switch must not discard any draft edits.
    click(required(pane,"creationStationCatalogEntry_user:test-user-preset"))
    assert draft.property("selectedCatalogKey")=="user:test-user-preset"
    assert draft.property("selectedRole")=="red" and draft.property("selectedHex")=="#123456"
    assert val(draft,"sourceReceipt")==state["published"]
    assert draft.editHsv(.2,.7,.8)
    edited=val(draft,"document")
    assert edited["palette"]["red"]!="#123456" and draft.property("draftDirty")
    click(required(pane,"creationStationCatalogEntry_original"))
    assert draft.property("selectedCatalogKey")=="user:test-user-preset" and val(draft,"document")==edited
    assert "SWITCH REFUSED" in draft.property("catalogNotice")
    click(required(frame,"creationStationMode_actions"))
    click(required(frame,"creationStationMode_palette"))
    assert val(draft,"document")==edited
    click(required(frame,"managedHeaderClose"))
    click(required(window,"postApolloCreationStationButton"))
    assert val(draft,"document")==edited
    assert (root/"state.json").read_bytes()==before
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
    click(required(pane,"creationStationCatalogEntry_bundled:dracula-oss"))
    pane=required(frame,"creationStationPalettePane")
    assert draft.editHsv(.6,.7,.8)
    assert draft.property("draftDirty") and draft.property("selectedHex")!="#282A36"
    edited_source=val(draft,"customSwatches")
    assert edited_source[0]["label"]=="Background"
    assert val(draft,"document")["palette"]==seed["palette"]
    click(required(pane,"creationStationCatalogEntry_bundled:catppuccin-latte"))
    assert val(draft,"customSwatches")==edited_source
    assert draft.property("selectedCatalogKey")=="bundled:dracula-oss"
    assert "SWITCH REFUSED" in draft.property("catalogNotice")
    window.close()
print("PASS: real pinned catalog and read-only user fixture, native exact named source load and user receipt, full-width swatches, dirty switch refusal and continuity")
