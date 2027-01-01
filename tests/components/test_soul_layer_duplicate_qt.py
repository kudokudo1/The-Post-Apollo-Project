"""Actual layer duplicate, metadata, clip/link independence and cold archive."""
import os,tempfile,json
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QEvent,Qt,QCoreApplication
from PySide6.QtGui import QGuiApplication,QKeyEvent
from PySide6.QtQuick import QQuickWindow
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtTest import QTest
app=QGuiApplication([]);engine=QQmlApplicationEngine()
with tempfile.TemporaryDirectory() as d:
    # Bare Qt only lacks the unused Quickshell external process boundary.
    # No renderer, document, keyboard or TextInput replacement.
    q=Path(d)/"Quickshell";q.mkdir();(q/"qmldir").write_text("module Quickshell\nsingleton Quickshell 1.0 Quickshell.qml\n")
    (q/"Quickshell.qml").write_text("pragma Singleton\nimport QtQuick\nQtObject {function shellPath(p){return p}}\n")
    io=q/"Io";io.mkdir();(io/"qmldir").write_text("module Quickshell.Io\nProcess 1.0 Process.qml\nStdioCollector 1.0 StdioCollector.qml\n")
    (io/"Process.qml").write_text("import QtQuick\nQtObject{property bool running:false;property bool stdinEnabled:false;property var command;property var stdout;signal started();signal exited(int code);onRunningChanged:if(running)throw 'unexpected process';function write(v){throw 'unexpected write'}}\n")
    (io/"StdioCollector.qml").write_text("import QtQuick\nQtObject{property string text:''}\n")
    # CPU location service is not exercised; keep it explicitly unavailable.
    location=Path(d)/"qs"/"services"/"location";location.mkdir(parents=True)
    (location/"qmldir").write_text("module qs.services.location\nsingleton PlaceRegistry 1.0 PlaceRegistry.qml\n")
    (location/"PlaceRegistry.qml").write_text("pragma Singleton\nimport QtQuick\nQtObject{readonly property string storageState:'unavailable';readonly property var effectivePlace:null}\n")
    engine.addImportPath(d)
    engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("soul_layer_duplicate_harness.qml").resolve())))
    assert engine.rootObjects();window=engine.rootObjects()[0];QTest.qWait(250)
    def find(name):
        items=[window.contentItem()]
        while items:
            i=items.pop()
            if i.objectName()==name:return i
            items.extend(i.childItems())
        raise AssertionError(name)



    from PySide6.QtCore import QPointF
    def state():return json.loads(window.state())
    def key(key,mods=Qt.ControlModifier):QTest.keyClick(window,key,mods);QTest.qWait(120)
    view=find("soulWorkspaceViewport")
    def wait_raster():
        for _ in range(100):
            if not view.property("rasterJob") and not view.property("sampleBinding"):break
            QTest.qWait(40)
        assert not view.property("rasterJob") and not view.property("sampleBinding"),state()
    def duplicate():
        b=find("soulPane6SecondRight_7");assert b.isVisible() and b.property("available"),state()
        p=b.mapToScene(QPointF(b.width()/2,b.height()/2)).toPoint()
        QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,p);QTest.qWait(140)
    def layer(id):return next(l for l in state()["layers"] if l["id"]==id)
    def raw(id):
        assert window.rawSample(id)
        return wait_sample()
    def wait_sample():
        for _ in range(100):
            QTest.qWait(40)
            if window.property("sampleBytes") is not None:break
        value=window.property("sampleBytes")
        assert value is not None,window.property("sampleError")
        return value.toVariant() if hasattr(value,"toVariant") else value
    assert window.prep();wait_raster();assert window.decorate(),state();QTest.qWait(150)
    original=layer("layer-2");assert original["protectAlpha"] and original["clipBaseId"]=="layer-1" and original["linkGroupId"] and original["layerStyle"]["outline"]["enabled"] and original["mask"]["content"]
    # Lock gating dims and cannot create.
    assert window.lock("layer-2",True);QTest.qWait(100)
    b=find("soulPane6SecondRight_7");assert not b.property("available")
    p=b.mapToScene(QPointF(b.width()/2,b.height()/2)).toPoint()
    QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,p);QTest.qWait(100);assert len(state()["layers"])==2
    assert window.lock("layer-2",False);QTest.qWait(100)
    before=state();original=layer("layer-2");pixels=raw("layer-2")
    assert any(pixels[i]>0 for i in range(3,len(pixels),4))
    duplicate();after=state();clone=layer(after["selected"])
    assert clone["id"]!="layer-2" and clone["name"]==original["name"]+" copy" and "linkGroupId" not in clone
    expected=dict(original);expected.pop("linkGroupId");expected.update(id=clone["id"],name=clone["name"])
    assert clone==expected and after["clip"]==[None,"layer-1","layer-1"],after
    assert raw(clone["id"])==pixels
    icon=find("soulDuplicateLayerIcon");grab=icon.grabToImage();QTest.qWait(120);im=grab.image()
    assert not im.isNull() and any(im.pixelColor(x,y).alpha()>100 for x in range(im.width()) for y in range(im.height()))
    key(Qt.Key_Z);assert state()["layers"]==before["layers"] and state()["selected"]=="layer-2" and state()["nextId"]==after["nextId"]
    key(Qt.Key_Z,Qt.ControlModifier|Qt.ShiftModifier);assert state()["layers"]==after["layers"] and state()["selected"]==clone["id"]
    assert window.select("layer-2");QTest.qWait(100);duplicate()
    assert layer(state()["selected"])["name"]==original["name"]+" copy 2"
    key(Qt.Key_Z);assert state()["layers"]==after["layers"]
    # Duplicate base after its contiguous dependents; never split or retarget.
    assert window.select("layer-1");QTest.qWait(100);duplicate()
    chain=state();assert chain["clip"]==[None,"layer-1","layer-1",None] and chain["layers"][-1]["id"]==chain["selected"],chain
    key(Qt.Key_Z);assert state()["layers"]==after["layers"]
    # Text is editable and unique at document level, not flattened.
    assert window.vectorText();QTest.qWait(100)
    first=layer(state()["selected"]);duplicate();second=layer(state()["selected"])
    assert first["storageType"]==second["storageType"]=="vector"
    mark=dict(first["content"][0]);mark["id"]=second["content"][0]["id"]
    assert mark==second["content"][0] and first["content"][0]["id"]!=mark["id"]
    # Coverage metadata and visibility survive; originals remain untouched.
    assert window.coverage();wait_raster();assert window.tintHide();QTest.qWait(100)
    coverage=layer(state()["selected"]);duplicate();copy_=layer(state()["selected"])
    expected=dict(coverage,id=copy_["id"],name=copy_["name"])
    assert copy_==expected and not copy_["visible"] and copy_["coverageTint"]=="#fa1234"
    assert window.folder();QTest.qWait(100)
    empty=state();assert find("soulPane6SecondRight_7").property("available")
    view.forceActiveFocus();key(Qt.Key_J)
    assert len(state()["folders"])==len(empty["folders"])+1 and state()["selectedFolder"]!=empty["selectedFolder"]
    key(Qt.Key_Z);assert state()["folders"]==empty["folders"] and state()["selectedFolder"]==empty["selectedFolder"]
    assert window.select(copy_["id"]);QTest.qWait(100)
    import subprocess,sys
    with tempfile.TemporaryDirectory() as data:
        env=dict(os.environ,XDG_DATA_HOME=data);script=Path(__file__).resolve().parents[2]/"scripts/soul/canvas_archive.py"
        def call(req):return json.loads(subprocess.run([sys.executable,"-B",str(script)],input=json.dumps(req)+"\n",text=True,capture_output=True,env=env,check=True).stdout)
        def cold_reopen():
            snap=json.loads(window.snapshot());saved=call({"operation":"save","source":None,"document":snap})["entry"]
            cold=call({"operation":"open","ref":saved["ref"]})["entry"]
            assert cold["document"]==snap and window.reopen(json.dumps(cold))
        cold_reopen()
        assert layer(copy_["id"])==copy_ and layer(second["id"])==second and layer(clone["id"])==clone
        # Separate deterministic solid-region canvas: unrelated native
        # font antialiasing must not obscure exact adjustment pixel replay.
        assert window.newAdjustmentBoard() and window.adjustment();QTest.qWait(100)
        adjust=layer(state()["selected"]);assert adjust["storageType"]=="adjustment" and adjust["adjustment"]["hue"]==120 and adjust["content"]==[]
        assert window.fullSample();one=wait_sample();idx=(15*120+15)*4
        assert one[idx+1]>245 and one[idx]<5 and one[idx+3]==255,one[idx:idx+4]
        before_adjust=state()
        duplicate();adjustcopy=layer(state()["selected"])
        assert adjustcopy==dict(adjust,id=adjustcopy["id"],name=adjustcopy["name"])
        after_adjust=state()
        assert window.fullSample();two=wait_sample()
        assert two[idx+2]>245 and two[idx+1]<5 and two[idx+3]==255,two[idx:idx+4]
        key(Qt.Key_Z);assert state()["layers"]==before_adjust["layers"] and window.fullSample();assert wait_sample()==one
        key(Qt.Key_Z,Qt.ControlModifier|Qt.ShiftModifier);assert state()["layers"]==after_adjust["layers"] and window.fullSample();assert wait_sample()==two
        cold_reopen();assert layer(adjustcopy["id"])==adjustcopy
        # True nested hierarchy duplicate, through native Ctrl+J from the
        # actual folder row (not a direct owner invocation).
        assert window.deepFixture();QTest.qWait(200)
        source=state();src=window.property("sourceFolder");nested=window.property("sourceNested")
        def folder(id):return next(f for f in state()["folders"] if f["id"]==id)
        def click(name):
            i=find(name);p=i.mapToScene(QPointF(i.width()/2,i.height()/2)).toPoint()
            QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,p);QTest.qWait(120)
        assert window.fullSample();source_pixels=wait_sample()
        click("soulFolderEntry_"+src);assert find("soulPane6List").hasActiveFocus();key(Qt.Key_J)
        after=state();clone_root=after["selectedFolder"];assert clone_root!=src
        assert len(after["folders"])==len(source["folders"])+2 and len(after["layers"])==len(source["layers"])+3
        assert folder(clone_root)["name"]=="Original folder copy" and folder(clone_root)["opacity"]==80
        clone_nested=next(f for f in after["folders"] if f.get("parentId")==clone_root)
        assert clone_nested["name"]=="Nested text" and clone_nested["collapsed"]
        orig=[l for l in source["layers"] if l.get("folderId") in (src,nested)]
        copies=[l for l in after["layers"] if l.get("folderId") in (clone_root,clone_nested["id"])]
        assert len(orig)==len(copies)==3
        ids={a["id"]:b["id"] for a,b in zip(orig,copies)}
        assert copies[1]["clipBaseId"]==ids[orig[0]["id"]] and copies[1]["mask"]==orig[1]["mask"]
        assert copies[2]["content"][0]["id"]!=orig[2]["content"][0]["id"] and not copies[2]["visible"]
        assert all(layer(a["id"])==a for a in orig)
        # Each independent folder alone has exactly the same composite.
        assert window.folderVisible(src,False) and window.fullSample();assert wait_sample()==source_pixels
        assert window.folderVisible(src,True)
        assert window.fullSample();combined=wait_sample()
        assert window.folderLocked(clone_root,True);key(Qt.Key_J);assert len(state()["folders"])==len(after["folders"])
        assert window.folderLocked(clone_root,False);key(Qt.Key_Z);assert state()["layers"]==source["layers"] and state()["folders"]==source["folders"]
        key(Qt.Key_Z,Qt.ControlModifier|Qt.ShiftModifier);assert state()["layers"]==after["layers"] and state()["folders"]==after["folders"]
        assert window.fullSample();assert wait_sample()==combined
        cold_reopen();assert state()["layers"]==after["layers"] and state()["folders"]==after["folders"]
        assert window.fullSample();assert wait_sample()==combined
        print("SOUL_DEEP_FOLDER_DUPLICATE_NATIVE_PASS Ctrl+J nested copy, remapped clip/text, mask and opacity, independent exact composite, lock/Undo/Redo/cold")

    print("SOUL_LAYER_DUPLICATE_NATIVE_PASS real button, exact pixels, raw metadata, distinct text/ink/link identity, safe clip chain, lock fade, Undo/Redo, actual duplicated adjustment twice-rendered and exact replay/cold archive")
