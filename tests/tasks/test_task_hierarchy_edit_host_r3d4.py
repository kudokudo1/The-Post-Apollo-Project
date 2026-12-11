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

class Bridge(QObject):
    def __init__(self,host):
        super().__init__();self.host=host
    @Slot(result=str)
    def snapshot(self):return json.dumps(self.host.snapshot())
    @Slot(str,result=bool)
    def review(self,raw):
        try:self.host.review(json.loads(raw));return True
        except (Error,ValueError):return False
    @Slot()
    def cancel(self):self.host.cancel()
    @Slot(result=str)
    def apply(self):
        try:return json.dumps({"ok":True,"snapshot":self.host.apply()})
        except Error as e:return json.dumps({"ok":False,"reason":str(e)})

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
            item=find(name);assert item is not None,name
            p=item.mapToScene(QPointF(item.width()/2,item.height()/2))
            QTest.mouseClick(root,Qt.MouseButton.LeftButton,Qt.KeyboardModifier.NoModifier,QPoint(round(p.x()),round(p.y())));settle()
        try:
            root.show();settle()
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
            click("select-b1")
            assert root.property("armed") is False and host.pending is None
            click("select-t1");click("edit-renameTask")
            entry=find("hierarchyEditTitle")
            entry.setProperty("text","Native task title");settle()
            click("reviewHierarchyEdit");assert root.property("armed") is True
            click("applyFixture")
            assert root.property("status")=="FIXTURE VERIFIED"
            assert any(r["id"]=="t1" and r["title"]=="Native task title" for r in host.snapshot()["rows"])
            print("R3d4/R3d5 real Qt review/apply SQLite readback and selection cancellation: PASS")
        finally:
            root.close();root.deleteLater();engine.deleteLater();app.processEvents();host.close()

if __name__=="__main__":
    suite=unittest.defaultTestLoader.loadTestsFromTestCase(HostTests)
    result=unittest.TextTestRunner(verbosity=2).run(suite)
    if not result.wasSuccessful():sys.exit(1)
    qt_test()
