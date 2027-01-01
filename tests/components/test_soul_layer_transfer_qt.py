"""Actual P6 transfer and combine bottom row."""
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
    engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("soul_layer_transfer_harness.qml").resolve())))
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
    ctrl=Qt.ControlModifier
    view=find("soulWorkspaceViewport")
    assert view.hasActiveFocus() and window.prep()
    def key(key,mods=ctrl):QTest.keyClick(window,key,mods);QTest.qWait(50)
    def wait_merge():
        for _ in range(100):
            if not view.property("mergeJob") and not view.property("sampleBinding"):break
            QTest.qWait(50)
        assert not view.property("mergeJob") and not view.property("sampleBinding"),state()
    def pick(x,y):
        p=window.point(x,y).toPoint();QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,p);QTest.qWait(300)
        for _ in range(40):
            if not view.property("sampleBinding"):break
            QTest.qWait(50)
        return state()["hex"]

    def click_slot(n):
        item=find("soulPane6SecondRight_"+str(n))
        rail=find("soulPane6LowerViewport")
        rail.setProperty("contentY",max(0,rail.property("contentHeight")-rail.height()))
        QTest.qWait(120)
        assert item.isVisible(),(n,item.width(),item.height(),rail.height(),rail.property("contentHeight"))
        p=item.mapToScene(QPointF(item.width()/2,item.height()/2)).toPoint()
        assert 0<=p.x()<window.width() and 0<=p.y()<window.height(),p
        QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,p);QTest.qWait(60)
    key(Qt.Key_I,Qt.NoModifier);expected=pick(34,25)
    assert expected.lower() not in ("#ff0000","#0000ff")
    before=state();key(Qt.Key_P,Qt.NoModifier)
    assert window.lock(True)
    click_slot(4);wait_merge()
    assert state()["layers"][1]["locked"] and not find("soulPane6SecondRight_4").property("available")
    assert window.lock(False)
    click_slot(4);wait_merge()
    after=state()
    assert after["selected"]=="layer-2" and after["nextId"]==before["nextId"]
    assert len(after["layers"])==2 and after["layers"][0]["id"]=="layer-1" and after["layers"][0]["storageType"]=="raster"
    source=dict(before["layers"][1]);source["content"]=[]
    assert after["layers"][1]==source and after["layers"][0]["name"]==before["layers"][0]["name"]
    key(Qt.Key_I,Qt.NoModifier);assert pick(34,25)==expected
    key(Qt.Key_Z);assert state()["layers"]==before["layers"] and state()["selected"]=="layer-2"
    key(Qt.Key_Z,ctrl|Qt.ShiftModifier);assert state()["layers"]==after["layers"]
    key(Qt.Key_Z);assert state()["layers"]==before["layers"]
    click_slot(5);wait_merge()
    assert len(state()["layers"])==1 and state()["selected"]=="layer-3"
    key(Qt.Key_I,Qt.NoModifier);assert pick(34,25)==expected
    key(Qt.Key_Z);assert state()["layers"]==before["layers"]
    # Both custom drawings are actual visible raster ink at the native dock size.
    for name in ["soulLayerTransferIcon","soulLayerCombineIcon"]:
        i=find(name);g=i.grabToImage();QTest.qWait(80);im=g.image()
        assert not im.isNull() and any(im.pixelColor(x,y).alpha()>100 for x in range(im.width()) for y in range(im.height()))
    assert not find("soulPane6SecondRight_7").property("showLabel")
    # The controls remain at the actual pane bottom while populated list scrolls.
    assert window.manyLayers()
    def burn(item):
        before=state();p=item.mapToScene(QPointF(item.width()/2,item.height()/2)).toPoint()
        QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,p);QTest.qWait(300)
        assert item.property("burnArmedState") and state()["layers"]==before["layers"] and state()["folders"]==before["folders"]
        QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,p);QTest.qWait(140)
        assert item.property("burnState")=="success",(item.property("burnState"),state()["notice"])
    for w,h in [(240,600),(110,380)]:
        window.resizeLayerPane(w,h);QTest.qWait(160)
        pane=find("soulPane6ModeOne");footer=find("soulPane6ActionFooter")
        host=find("soulPane6ListHost");listing=find("soulPane6List")
        header=find("soulPane6Choice_1")
        before_footer=footer.mapToScene(QPointF(0,0))
        before_header=header.mapToScene(QPointF(0,0))
        assert abs(footer.y()+footer.height()-pane.height())<1.1,(w,h,pane.width(),pane.height(),footer.y(),footer.height(),pane.property("bodyOverflow"),find("soulPane6BodyViewport").property("contentHeight"))
        assert host.y()+host.height()<footer.y() and listing.height()>20
        assert host.property("overflow")
        assert find("soulPane6ListBackground").property("color").alphaF()<.5
        assert find("soulPane6ListTopDivider").height()==find("soulPane6ListBottomDivider").height()==1
        # Native scrollbar pointer to top/bottom, not direct list content writes.
        bar=find("soulPane6ListScrollbar")
        def click_at(item,x,y):
            p=item.mapToScene(QPointF(x,y)).toPoint()
            QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,p);QTest.qWait(120)
        click_at(bar,bar.width()/2,2)
        y1=listing.property("contentY")
        click_at(bar,bar.width()/2,bar.height()-2)
        assert listing.property("contentY")>y1,(w,h,y1,listing.property("contentY"))
        assert footer.mapToScene(QPointF(0,0))==before_footer and header.mapToScene(QPointF(0,0))==before_header
        # Exact control grouping: creation + folder + delete below the
        # list, transfer/combine/duplicate above it.
        for n in (1,2,3,6,8):
            btn=find("soulPane6SecondRight_"+str(n))
            assert btn.isVisible() and btn.width()>=16,(w,h,n,btn.width(),footer.height())
            assert btn.mapToScene(QPointF(0,0)).y()>=before_footer.y()
        upper=find("soulPane6LowerViewport")
        if upper.property("contentHeight")>upper.height():
            upperBar=find("soulPane6LowerScrollbar")
            click_at(upperBar,upperBar.width()/2,upperBar.height()-2)
            assert upper.property("contentY")>0
        for n in (4,5,7):
            btn=find("soulPane6SecondRight_"+str(n))
            assert btn.isVisible() and btn.width()>=16,(w,h,n,btn.width())
            assert btn.mapToScene(QPointF(0,btn.height())).y()<=host.mapToScene(QPointF(0,0)).y()
        coverage=find("soulNew8BitLayer");binary=find("soulNew1BitLayer")
        assert coverage.isVisible() and coverage.mapToScene(QPointF(0,0)).y()>=before_footer.y()
        def order(btn):
            pt=btn.mapToScene(QPointF(0,0));return (pt.y(),pt.x())
        assert order(find("soulPane6SecondRight_2"))<order(coverage)<order(binary)<order(find("soulPane6SecondRight_3"))
        delete=find("soulPane6SecondRight_8")
        assert abs(delete.mapToScene(QPointF(delete.width(),0)).x()-(footer.mapToScene(QPointF(footer.width(),0)).x()))<=3.1
        count=len(state()["layers"])
        click_at(find("soulPane6SecondRight_1"),find("soulPane6SecondRight_1").width()/2,find("soulPane6SecondRight_1").height()/2)
        assert len(state()["layers"])==count+1
        mask=find("soulPane6SecondRight_6")
        click_at(mask,mask.width()/2,mask.height()/2);assert mask.property("selected")
        click_at(mask,mask.width()/2,mask.height()/2);assert not mask.property("selected")
        delete=find("soulPane6SecondRight_8")
        burn(delete);assert len(state()["layers"])==count
        for button,kind in [(coverage,"coverage8"),(binary,"coverage1")]:
            click_at(button,button.width()/2,button.height()/2)
            assert len(state()["layers"])==count+1 and state()["layers"][-1]["storageType"]==kind
            burn(delete);assert len(state()["layers"])==count
    # A genuinely too-short layout cannot fit both hard bands after Fill.
    # The entire body must offer its reserved scrollbar and expose the footer,
    # not clip it under the panel. At adequate height the previous pinned
    # geometry assertions remain mandatory (including narrow width).
    window.resizeLayerPane(110,300);QTest.qWait(160)
    pane=find("soulPane6ModeOne");body=find("soulPane6BodyViewport");footer=find("soulPane6ActionFooter")
    assert pane.property("bodyOverflow") and body.property("contentHeight")>body.height()
    bar=find("soulPane6BodyScrollbar");assert bar.isVisible();click_at(bar,bar.width()/2,bar.height()-2)
    assert abs(body.property("contentY")-(body.property("contentHeight")-body.height()))<2
    end=footer.mapToItem(body,QPointF(0,footer.height())).y();assert abs(end-body.height())<2
    window.resizeLayerPane(240,600);QTest.qWait(160)
    def click(name):
        i=find(name);click_at(i,i.width()/2,i.height()/2)
    # Delete now clears pigment (empty layers remain unchanged); only
    # explicit Burn deletes a whole layer or folder. Native text stays native.
    click("soulPane6SecondRight_1");QTest.qWait(100)
    lid=state()["selected"];before=state()
    click("soulLayerEntry_"+lid);assert find("soulPane6List").hasActiveFocus()
    key(Qt.Key_Delete,Qt.NoModifier);assert state()["layers"]==before["layers"]
    view.forceActiveFocus();key(Qt.Key_Delete,Qt.NoModifier);assert state()["layers"]==before["layers"]
    textfield=find("mergeText");textfield.forceActiveFocus();textfield.setProperty("cursorPosition",0)
    key(Qt.Key_Delete,Qt.NoModifier);assert textfield.property("text")=="bc" and state()["layers"]==before["layers"]
    burn(find("soulPane6SecondRight_8"));assert not any(l["id"]==lid for l in state()["layers"])
    key(Qt.Key_Z);assert state()["layers"]==before["layers"]
    # Empty folder Delete does nothing; deliberate trash remains its own
    # chronological action with exact Undo/Redo.
    assert window.newFolder();QTest.qWait(80)
    before=state();fid=before["selectedFolder"];assert fid
    click("soulFolderEntry_"+fid);assert find("soulPane6List").hasActiveFocus();key(Qt.Key_Delete,Qt.NoModifier)
    assert state()["folders"]==before["folders"]
    burn(find("soulPane6SecondRight_8"));assert not any(f["id"]==fid for f in state()["folders"])
    key(Qt.Key_Z);assert state()["folders"]==before["folders"] and state()["selectedFolder"]==fid
    key(Qt.Key_Z,ctrl|Qt.ShiftModifier);assert not any(f["id"]==fid for f in state()["folders"])
    # Nested hidden/collapsed content is included and cannot bypass a child lock.
    assert window.nestedFolderFixture();QTest.qWait(100)
    root_id=window.property("rootFolder");nested_id=window.property("nestedFolder")
    assert window.folderDescendantLock(True);QTest.qWait(60)
    locked=state();delete=find("soulPane6SecondRight_8")
    assert not delete.property("available")
    click("soulPane6SecondRight_8");assert state()["layers"]==locked["layers"] and state()["folders"]==locked["folders"]
    assert window.folderDescendantLock(False);QTest.qWait(60)
    assert window.folderAncestorLock(True);QTest.qWait(60)
    assert not delete.property("available")
    assert window.folderAncestorLock(False);QTest.qWait(60)
    before=state();assert delete.property("available")
    click("soulFolderEntry_"+root_id);key(Qt.Key_Delete,Qt.NoModifier)
    assert state()["layers"]==before["layers"] and state()["folders"]==before["folders"]
    # The explicit L menu Delete continues to expose the scoped review.
    click("soulRailTool_layer");action=find("soulLayer_delete");scroll=find("soulLayerScroll")
    y=action.mapToItem(scroll,QPointF(0,0)).y()+scroll.property("contentY")
    scroll.setProperty("contentY",max(0,min(scroll.property("contentHeight")-scroll.height(),y-2)));QTest.qWait(100)
    click("soulLayer_delete");assert find("soulConfirmDeleteLayer").isVisible()
    click("soulCancelDeleteLayer");click("soulLayerBack")
    assert state()["layers"]==before["layers"] and state()["folders"]==before["folders"]
    click("soulPane6SecondRight_8");assert delete.property("burnArmedState") and state()["folders"]==before["folders"]
    # A lock arriving while the exact Burn target is armed retires intent.
    assert window.folderDescendantLock(True);QTest.qWait(300)
    assert not delete.property("available") and not delete.property("burnArmedState")
    click("soulPane6SecondRight_8");assert any(f["id"]==root_id for f in state()["folders"])
    assert window.folderDescendantLock(False);QTest.qWait(80)
    burn(delete)
    after=state()
    assert not any(f["id"] in (root_id,nested_id) for f in after["folders"])
    assert len(after["layers"])==len(before["layers"])-2
    assert after["layers"]==[l for l in before["layers"] if l.get("folderId") not in (root_id,nested_id)]
    key(Qt.Key_Z);assert state()["layers"]==before["layers"] and state()["folders"]==before["folders"] and state()["selectedFolder"]==root_id
    key(Qt.Key_Z,ctrl|Qt.ShiftModifier);assert state()["layers"]==after["layers"] and state()["folders"]==after["folders"]
    import subprocess,sys
    with tempfile.TemporaryDirectory() as data:
        env=dict(os.environ,XDG_DATA_HOME=data);script=Path(__file__).resolve().parents[2]/"scripts/soul/canvas_archive.py"
        def call(request):return json.loads(subprocess.run([sys.executable,"-B",str(script)],input=json.dumps(request)+"\n",text=True,capture_output=True,env=env,check=True).stdout)
        snap=json.loads(window.snapshot())
        entry=call({"operation":"save","source":None,"document":snap})["entry"]
        cold=call({"operation":"open","ref":entry["ref"]})["entry"]
        assert cold["document"]==snap and window.reopen(json.dumps(cold))
        assert state()["layers"]==after["layers"] and state()["folders"]==after["folders"]
    print("SOUL_LAYER_TRANSFER_NATIVE_PASS pinned footer/list scroll compact and tall, translucent list, dividers, actual Add and actual slots4/5, source preserved+emptied, lower exact identity/pigment, lock refusal, Undo/Redo and icons, empty/nested folder Delete, protected/changed confirmation refusal, exact atomic Undo/Redo and cold archive")
