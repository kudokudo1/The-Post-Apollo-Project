import os
import sys
import tempfile
import time
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
sys.path.insert(0,str(Path(__file__).parent/"fixtures"))
from PySide6.QtCore import QUrl,QPoint,QPointF,Qt,QElapsedTimer
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlEngine,QQmlComponent
from PySide6.QtQuick import QQuickWindow
from PySide6.QtTest import QTest
from TaskHierarchySqliteR3c2 import initialize,read
from TaskProjectPersistentQtHostR3j import Bridge
from test_task_hierarchy_sqlite_r3c2 import baseline

app=QGuiApplication([])
def wait_for(predicate):
    timer=QElapsedTimer();timer.start()
    while not predicate():
        assert timer.elapsed()<8000,"Timed out waiting for native persistence"
        app.processEvents();time.sleep(0.02)
    settle()
def settle():
    # Qt event processing plus a Python sleep releases the GIL to the worker.
    # QTest.qWait alone can starve the Python worker during synthetic tests.
    end=time.monotonic()+0.08
    while time.monotonic()<end:
        app.processEvents();time.sleep(0.01)
    app.processEvents()
with tempfile.TemporaryDirectory() as temp:
    base=Path(temp)
    stub=base/"Quickshell";stub.mkdir()
    (stub/"qmldir").write_text("module Quickshell\nStub 1.0 Stub.qml\n")
    (stub/"Stub.qml").write_text("import QtQuick\nItem {}\n")
    file=base/"hierarchy-r3c2.db"
    initialize(file,baseline())
    def launch():
        bridge=Bridge(file,"p1")
        engine=QQmlEngine();engine.addImportPath(temp)
        engine.rootContext().setContextProperty("testPersistentHost",bridge)
        comp=QQmlComponent(engine,QUrl.fromLocalFile(str((Path(__file__).parent/"fixtures/ProjectFolderPersistentHarness.qml").resolve())))
        window=comp.create()
        assert isinstance(window,QQuickWindow),"\n".join(map(str,comp.errors()))
        window.show()
        return bridge,engine,comp,window
    bridge,engine,comp,window=launch()
    def find(name):
        def walk(item):
            if item.objectName()==name:return item
            for child in item.childItems():
                result=walk(child)
                if result is not None:return result
        return walk(window.contentItem())
    def pane():return find("projectFolderDraft")
    def point(item,y=None):
        assert item is not None
        p=item.mapToScene(QPointF(item.width()/2,item.height()/2 if y is None else y))
        return QPoint(round(p.x()),round(p.y()))
    def click(name):
        item=find(name);assert item is not None,name
        QTest.mouseClick(window,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,point(item))
        settle()
    def ready():
        p=pane()
        return p is not None and p.property("persistent") and p.property("canEdit") and p.property("message")=="SAVED // TEST DATABASE"
    def rev():return read(file)["state"]["revision"]
    def wait_edit(old):
        def finished():
            message=pane().property("message")
            assert not message.startswith("NOT CONFIRMED"),message
            return ready() and rev()==old+1
        try:wait_for(finished)
        except AssertionError as exc:
            raise AssertionError(f"{exc}; message={pane().property('message')}; busy={pane().property('busy')}; revision={rev()}; expected={old+1}; selected={pane().property('selected')}; worker_pending={bridge.pending}") from exc
    def nodes():
        s=pane().property("state")
        s=s.toVariant() if hasattr(s,"toVariant") else s
        return {n["id"]:n for n in s["nodes"]}
    def close():
        window.close();window.deleteLater();app.processEvents()
        bridge.close();engine.deleteLater();app.processEvents()
    try:
        wait_for(ready)
        initial=nodes()
        assert set(initial)=={"b1","b2","t1","t2","t3"},initial
        assert initial["b1"]["parent"] is None and initial["b2"]["parent"] is None,initial
        assert initial["t1"]["parent"]=="b1",initial
        print("PASS: initial persistent snapshot preserves root nulls and parent IDs",flush=True)
        wait_for(lambda:find("draftSelect-b1") is not None)
        assert find("folderDraftList").property("count")==len(initial)
        print("PASS: initial persistent records instantiated in actual PROJECTS list",flush=True)
        click("draftSelect-b1")
        assert pane().property("selected")=="b1","Folder selection gesture not received"
        find("folderDraftName").setProperty("text","Nested")
        wait_for(lambda:find("newDraftFolder").property("available") and find("newDraftFolder").isEnabled())
        old=rev();click("newDraftFolder");wait_edit(old)
        assert nodes()["b3"]["parent"]=="b1"
        print("PASS: direct folder creation persisted and displayed",flush=True)
        old=rev();click("draftProgress-b3");wait_edit(old)
        assert not nodes()["b3"]["showProgress"]
        print("PASS: folder preference persisted",flush=True)
        old=rev()
        QTest.mousePress(window,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,point(find("drag-t1")))
        target=point(find("draftSelect-b3"),y=14)
        QTest.mouseMove(window,target,100)
        settle()
        assert pane().property("hoverId")=="b3" and pane().property("hoverZone")=="inside","Drag target not received"
        QTest.mouseRelease(window,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,target)
        wait_edit(old)
        assert nodes()["t1"]["parent"]=="b3"
        print("PASS: pointer drop persisted",flush=True)
        old=rev();click("draftCheck-t1");wait_edit(old)
        assert nodes()["t1"]["done"]
        print("PASS: completion persisted",flush=True)
        click("draftRename-t1")
        find("folderDraftName").setProperty("text","Renamed")
        old=rev()
        QTest.keyClick(window,Qt.Key.Key_Return);wait_edit(old)
        assert nodes()["t1"]["title"]=="Renamed"
        click("draftSelect-b3")
        old=rev();click("removeDraft");wait_edit(old)
        assert "b3" not in nodes() and "t1" not in nodes()
        old=rev();click("undoDraft");wait_edit(old)
        assert nodes()["t1"]["title"]=="Renamed"
        assert nodes()["t1"]["done"]
        expected=nodes()
    finally:close()
    bridge,engine,comp,window=launch()
    try:
        wait_for(ready)
        assert nodes()==expected
        assert pane().property("redoCount")==1
        old=rev();click("redoDraft");wait_edit(old)
        assert "b3" not in nodes()
        old=rev();click("undoDraft");wait_edit(old)
        assert nodes()==expected
        print("R3j actual PROJECTS controls, SQLite readback, window reopen and durable history: PASS")
    finally:close()
