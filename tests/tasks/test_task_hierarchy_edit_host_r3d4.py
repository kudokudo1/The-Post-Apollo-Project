"""Actual Qt + disposable SQLite round-trip; never a live host."""
import os
import sys
import json
import tempfile
from pathlib import Path
import unittest
sys.path.insert(0,str(Path(__file__).parent/"fixtures"))
from TaskHierarchyEditHostR3d4 import Host
from TaskHierarchySqliteR3c2 import Error, read
from TaskHierarchyTransactionsR3c2b import mutate
from test_task_hierarchy_sqlite_r3c2 import baseline
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QObject,Slot,QUrl,QPoint,QPointF,Qt,QMetaObject
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlComponent,QQmlEngine
from PySide6.QtQuick import QQuickWindow
from PySide6.QtTest import QTest

from TaskHierarchyQtBridgeR3f import Bridge

def preview(host,q):
    return {"ok":True,"writeReady":False,"revision":host.snapshot()["revision"],"request":q}

class HostTests(unittest.TestCase):
    def setUp(self):
        self.host=Host(baseline());self.addCleanup(self.host.close)
    def test_review_no_write_then_single_apply(self):
        before=read(self.host.file)
        self.host.review(preview(self.host,{"action":"createBucket","projectId":"p1","parentId":"b1","position":2,"title":"New"}))
        self.assertEqual(read(self.host.file),before)
        result=self.host.apply()
        self.assertEqual(result["revision"],before["state"]["revision"]+1)
        self.assertTrue(any(r["title"]=="New" for r in result["rows"]))
        with self.assertRaisesRegex(Error,"NO_REVIEWED_REQUEST"):self.host.apply()
    def test_cancel_and_stale(self):
        p=preview(self.host,{"action":"renameBucket","id":"b2","title":"Reviewed"})
        self.host.review(p);self.host.cancel()
        with self.assertRaisesRegex(Error,"NO_REVIEWED_REQUEST"):self.host.apply()
        self.host.review(p)
        old=read(self.host.file)
        mutate(self.host.file,old["state"]["revision"],old["digest"],{"action":"renameBucket","id":"b2","title":"Other"})
        with self.assertRaisesRegex(Error,"STALE_BASELINE"):self.host.apply()
        with self.assertRaisesRegex(Error,"STALE_OR_INVALID_PREVIEW"):self.host.review(p)
    def test_transaction_refusal(self):
        old=read(self.host.file)
        self.host.review(preview(self.host,{"action":"deleteBucket","id":"b1","confirmed":True}))
        with self.assertRaisesRegex(Error,"CHILDREN_PRESENT"):self.host.apply()
        self.assertEqual(read(self.host.file),old)

    def test_remaining_operations(self):
        def apply(q):
            self.host.review(preview(self.host,q))
            return self.host.apply()
        old=read(self.host.file)["state"]
        result=apply({"action":"renameTask","id":"t1","title":"New title"})
        self.assertTrue(any(r["id"]=="t1" and r["title"]=="New title" for r in result["rows"]))
        result=apply({"action":"complete","id":"t3","done":True})
        self.assertTrue(next(r for r in result["rows"] if r["id"]=="t3")["done"])
        result=apply({"action":"detachLastSubtask","id":"t3","confirmed":True,"parentDone":False})
        self.assertEqual(next(r for r in result["rows"] if r["id"]=="t3")["parentId"],"b1")
        result=apply({"action":"move","id":"t3","parentId":"b2","position":0})
        self.assertEqual(next(r for r in result["rows"] if r["id"]=="t3")["parentId"],"b2")
        new=read(self.host.file)["state"]
        self.assertEqual(new["revision"],old["revision"]+4)
        self.assertEqual(new["origins"],old["origins"])
        self.assertEqual(new["model"]["operations"],old["model"]["operations"])

    def test_progress_leaf_only_and_transfer(self):
        def apply(q):
            self.host.review(preview(self.host,q))
            return self.host.apply()
        def counts(s,id):
            p=next(r["progress"] for r in s["rows"] if r["id"]==id)
            return (p["done"],p["total"])
        initial=self.host.snapshot()
        self.assertEqual(counts(initial,"b1"),(0,2))
        self.assertEqual(counts(initial,"t2"),(0,1))
        self.assertEqual(counts(initial,"b2"),(0,0))
        self.assertIsNone(next(r["progress"]["percent"] for r in initial["rows"] if r["id"]=="b2"))
        self.assertEqual(initial["overall"]["total"],3)
        completed=apply({"action":"complete","id":"t3","done":True})
        self.assertEqual(counts(completed,"t2"),(1,1))
        self.assertEqual(counts(completed,"b1"),(1,2))
        self.assertEqual(completed["overall"]["done"],1)
        self.assertEqual(completed["projects"][1]["done"],1)
        reopened=apply({"action":"complete","id":"t3","done":False})
        self.assertEqual(counts(reopened,"b1"),(0,2))
        apply({"action":"complete","id":"t1","done":True})
        grouped=apply({"action":"create","projectId":"p1","parentId":"t1","position":0,
                       "title":"New child","confirmFirstChild":True})
        self.assertEqual(counts(grouped,"t1"),(0,1))
        self.assertEqual(grouped["overall"]["done"],0)
        moved=apply({"action":"move","id":"t2","parentId":"b2","position":0})
        self.assertEqual(counts(moved,"b1"),(0,1))
        self.assertEqual(counts(moved,"b2"),(0,1))
        self.assertEqual(moved["overall"]["total"],3)
        self.assertEqual(self.host.snapshot(),moved)

def qt_test():
    app=QGuiApplication.instance() or QGuiApplication([])
    host=Host(baseline())
    with tempfile.TemporaryDirectory() as temp:
        stub=Path(temp)/"Quickshell";stub.mkdir()
        (stub/"qmldir").write_text("module Quickshell\nStub 1.0 Stub.qml\n")
        (stub/"Stub.qml").write_text("import QtQuick\nItem {}\n")
        engine=QQmlEngine();engine.addImportPath(temp)
        bridge=Bridge(host);engine.rootContext().setContextProperty("fixtureHost",bridge)
        component=QQmlComponent(engine,QUrl.fromLocalFile(str((Path(__file__).parent/"fixtures/HierarchyR3d4Harness.qml").resolve())))
        root=component.create()
        assert root is not None,"\n".join(map(str,component.errors()))
        assert isinstance(root,QQuickWindow),type(root)
        def settle():app.processEvents();QTest.qWait(80);app.processEvents()
        def find(name):
            def walk(item):
                if item.objectName()==name:return item
                for child in item.childItems():
                    got=walk(child)
                    if got is not None:return got
            return walk(root.contentItem())
        def click(name):
            # A cached ListView delegate can exist outside its clipped viewport.
            # Scroll to the intended row without changing selection or review.
            row_click=name.startswith(("select-","expand-"))
            if row_click:
                ident=name.split("-",1)[1]
                tree=find("hierarchyTree");view=find("hierarchyList")
                rows=tree.property("visibleRows").toVariant()
                index=next(i for i,row in enumerate(rows) if row["id"]==ident)
                start=sum((54 if row.get("progress") else 34)+view.property("spacing")
                          for row in rows[:index])
                origin=view.property("originY")
                end=origin+max(0,view.property("contentHeight")-view.height())
                view.setProperty("contentY",min(end,max(origin,origin+start)))
                settle()
            item=find(name);assert item is not None,name
            assert item.isVisible() and item.width()>0 and item.height()>0,name
            p=item.mapToScene(QPointF(item.width()/2,item.height()/2))
            if row_click:
                local=view.mapFromScene(p)
                assert 0<=local.x()<view.width() and 0<=local.y()<view.height(),(
                    name,local,view.property("contentY"),view.height())
            QTest.mouseClick(root,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,QPoint(round(p.x()),round(p.y())));settle()
            if name.startswith("select-"):
                assert tree.property("selectedId")==ident,(name,tree.property("selectedId"))
        try:
            root.show();settle()
            assert root.color().name().lower()=="#1b0623"
            for width,height in [(280,440),(1600,1000),(360,560)]:
                root.resize(width,height);settle()
                surface=find("previewSurface");tree=find("hierarchyTree")
                editor=find("hierarchyEditor");footer=find("fixtureFooter")
                assert 0<surface.width()<=680
                assert abs(surface.x()+(surface.width()-width)/2)<1
                assert tree.height()<=tree.property("preferredHeight")+0.01
                assert abs(editor.y()-tree.height()-6)<1
                assert abs(footer.y()-editor.y()-editor.height()-6)<1
                assert footer.y()+footer.height()<=surface.height()+0.01
                assert 0<=find("progressRail").width()<=240
                assert find("progressCounts").property("font").pixelSize()==12
                if width==1600:
                    assert footer.y()+footer.height()<height-100
            print("R3f2 dark surface, bounded width, compact controls and readable progress: PASS")
            click("select-b2");click("edit-renameBucket")
            entry=find("hierarchyEditTitle");assert entry is not None
            entry.setProperty("text","Native rename");settle()
            old=read(host.file)
            click("reviewHierarchyEdit")
            assert root.property("armed") is True
            assert read(host.file)==old
            click("applyFixture")
            assert root.property("status")=="FIXTURE VERIFIED"
            assert any(r["title"]=="Native rename" for r in host.snapshot()["rows"])
            assert root.property("armed") is False
            click("edit-renameBucket");entry=find("hierarchyEditTitle")
            entry.setProperty("text","Canceled rename");settle()
            click("reviewHierarchyEdit")
            assert root.property("armed") is True
            before_cancel=read(host.file)
            click("select-b1")
            assert root.property("armed") is False and host.pending is None
            assert read(host.file)==before_cancel
            click("select-t1");click("edit-renameTask")
            entry=find("hierarchyEditTitle")
            entry.setProperty("text","Native task title");settle()
            click("reviewHierarchyEdit");assert root.property("armed") is True
            click("applyFixture")
            assert root.property("status")=="FIXTURE VERIFIED"
            assert any(r["id"]=="t1" and r["title"]=="Native task title" for r in host.snapshot()["rows"])
            assert find("workspaceProgress").property("displayText")=="0/3 // 0%"
            click("select-t3")
            click("edit-complete");click("reviewHierarchyEdit")
            assert root.property("armed") is True
            assert find("workspaceProgress").property("displayText")=="0/3 // 0%"
            click("applyFixture")
            assert root.property("status")=="FIXTURE VERIFIED"
            assert find("workspaceProgress").property("displayText")=="1/3 // 33%"
            assert find("projectProgress").property("displayText")=="1/2 // 50%"
            assert find("progress-b1").property("displayText")=="1/2 // 50%"
            assert find("progress-t2").property("displayText")=="1/1 // 100%"
            click("expand-b1")
            assert find("progress-b1").property("displayText")=="1/2 // 50%"
            assert find("workspaceProgress").property("displayText")=="1/3 // 33%"
            print("R3d4/R3d5/R3e real Qt editing, readback and progress propagation: PASS")
        finally:
            root.close();root.deleteLater();engine.deleteLater();app.processEvents();host.close()

if __name__=="__main__":
    suite=unittest.defaultTestLoader.loadTestsFromTestCase(HostTests)
    result=unittest.TextTestRunner(verbosity=2).run(suite)
    if not result.wasSuccessful():sys.exit(1)
    qt_test()
