"""Exercise the real Notes owner, not an AI permission fixture."""
import importlib.util
import itertools
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

SCRIPT=Path(__file__).resolve().parents[2]/"scripts/notes/json_writer_authority.py"
spec=importlib.util.spec_from_file_location("notes_authority",SCRIPT)
owner=importlib.util.module_from_spec(spec)
spec.loader.exec_module(owner)
FIELDS=("id","title","revision","body")


def document():
    return {"version":3,"nextId":3,"nextFolderId":1,"folders":[],"notes":[
        {"id":"n1","title":"Saved lantern","body":"Unicode: 雪 🌲","revision":1,
         "createdAtMs":1,"updatedAtMs":1,"folderId":None,"favorite":True,"tags":["private"]},
        {"id":"n2","title":"Excluded sentinel","body":"Excluded body","revision":1,
         "createdAtMs":1,"updatedAtMs":1,"folderId":None,"favorite":False,"tags":[]}]}


def snapshot(root):
    return {p.name:(p.read_bytes(),p.stat().st_mtime_ns,p.stat().st_ino)
            for p in root.iterdir() if p.is_file()}


class OwnerProjection(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root=Path(self.tmp.name)
        self.doc=document()

    def initialize(self):
        self.hash=owner.save(self.root,owner.load(self.root)["sourceHash"],
                             json.dumps(self.doc,ensure_ascii=False))["sourceHash"]

    def read(self,fields=FIELDS,ident="n1",revision=1,expected=None):
        return owner.acquire_note_projection(self.root,self.hash if expected is None else expected,
                                             ident,revision,fields)

    def test_all_exact_field_subsets(self):
        self.initialize()
        before=snapshot(self.root)
        for count in range(1,5):
            for fields in itertools.combinations(FIELDS,count):
                with self.subTest(fields=fields):
                    self.assertEqual(self.read(fields),{f:self.doc["notes"][0][f] for f in fields})
        self.assertEqual(snapshot(self.root),before)

    def test_missing_storage_never_initialized(self):
        for root in (self.root/"missing",self.root):
            with self.assertRaises(owner.Rejected):
                owner.acquire_note_projection(root,"a"*64,"n1",1,FIELDS)
        self.assertEqual(list(self.root.iterdir()),[])

    def test_missing_marker_never_recreated(self):
        self.initialize()
        (self.root/owner.OWNER).unlink()
        before=snapshot(self.root)
        with self.assertRaises(owner.Rejected):
            self.read()
        self.assertEqual(snapshot(self.root),before)

    def test_missing_lock_never_recreated(self):
        self.initialize()
        (self.root/owner.LOCK).unlink()
        before=snapshot(self.root)
        with self.assertRaises(owner.Rejected):
            self.read()
        self.assertEqual(snapshot(self.root),before)

    def test_exact_scope(self):
        self.initialize()
        before=snapshot(self.root)
        for args in ({"ident":"n3"},{"revision":2},{"revision":True},{"ident":"../n1"},
                     {"fields":()},{"fields":("body","id")},{"fields":("body","body")},
                     {"fields":("tags",)},{"fields":["id"]},{"expected":"ABSENT"}):
            with self.subTest(args=args),self.assertRaises(owner.Rejected):
                self.read(**args)
        self.assertEqual(snapshot(self.root),before)

    def test_saved_revision_and_source_freshness(self):
        self.initialize()
        old=self.hash
        self.doc["notes"][0].update(body="New body",revision=2,updatedAtMs=2)
        self.hash=owner.save(self.root,old,json.dumps(self.doc))["sourceHash"]
        with self.assertRaises(owner.Rejected):
            self.read(expected=old)
        with self.assertRaises(owner.Rejected):
            self.read()
        self.assertEqual(self.read(("body",),revision=2),{"body":"New body"})
        old=self.hash
        self.doc["notes"][1].update(body="Unrelated change",revision=2,updatedAtMs=2)
        self.hash=owner.save(self.root,old,json.dumps(self.doc))["sourceHash"]
        with self.assertRaises(owner.Rejected):
            self.read(revision=2,expected=old)

    def test_writer_busy_refuses(self):
        self.initialize()
        with owner.ownership(self.root):
            with self.assertRaisesRegex(owner.Rejected,"WRITER_BUSY"):
                self.read()
        self.assertEqual(self.read(("id",)),{"id":"n1"})

    def test_non_json_authority_refused(self):
        self.initialize()
        (self.root/owner.OWNER).write_bytes(b'{"version":1,"owner":"FROZEN"}')
        with self.assertRaises(owner.Rejected):
            self.read()

    def test_invalid_source_not_projected_even_with_matching_hash(self):
        self.initialize()
        raw=b'{"version":3,"version":3}'
        (self.root/owner.SOURCE).write_bytes(raw)
        with self.assertRaises(owner.Rejected):
            self.read(expected=owner.digest(raw))

    def test_detached_projection(self):
        self.initialize()
        result=self.read()
        result["body"]="Changed locally"
        self.assertEqual(self.read()["body"],self.doc["notes"][0]["body"])


    def wire_check(self, scope, expected=None, raw=None):
        frame={"id":"1","op":"ai_scope_check","expected":self.hash if expected is None else expected,
               "source":scope}
        if raw is None:
            raw=json.dumps(frame).encode()+b"\n"
        result=subprocess.run([sys.executable,"-I","-B",str(SCRIPT),str(self.root)],
                              input=raw,capture_output=True,timeout=10)
        self.assertEqual(result.returncode,0,result.stderr)
        reply=json.loads(result.stdout)
        self.assertEqual(reply["id"],"1")
        self.assertEqual(reply["op"],"ai_scope_check")
        return reply

    def test_local_wire_check_metadata_only(self):
        self.initialize()
        before=snapshot(self.root)
        for fields in (["body"],list(FIELDS),["id","revision"]):
            scope={"note":"n1","revision":1,"fields":fields}
            reply=self.wire_check(scope)
            self.assertEqual(reply,{"id":"1","op":"ai_scope_check","ok":True,"error":"",
                                    "data":{"sourceHash":self.hash,**scope}})
            self.assertNotIn("Unicode",json.dumps(reply))
            self.assertNotIn("Saved lantern",json.dumps(reply))
        self.assertEqual(snapshot(self.root),before)

    def test_local_wire_check_refuses_changed_or_widened_scope(self):
        self.initialize()
        scope={"note":"n1","revision":1,"fields":["body"]}
        before=snapshot(self.root)
        for bad in ({**scope,"revision":2},{**scope,"fields":["body","tags"]},
                    {**scope,"grant":True},{**scope,"note":"n3"}):
            reply=self.wire_check(bad)
            self.assertFalse(reply["ok"])
            self.assertIsNone(reply["data"])
        reply=self.wire_check(scope,expected="a"*64)
        self.assertFalse(reply["ok"])
        self.assertIsNone(reply["data"])
        raw=(json.dumps({"id":"1","op":"ai_scope_check","expected":self.hash,
                         "source":scope})[:-1]+',"source":'+json.dumps(scope)+'}\n').encode()
        reply=self.wire_check(scope,raw=raw)
        self.assertFalse(reply["ok"])
        self.assertIsNone(reply["data"])
        self.assertEqual(snapshot(self.root),before)

    def test_local_wire_check_respects_writer_lock(self):
        self.initialize()
        scope={"note":"n1","revision":1,"fields":["body"]}
        with owner.ownership(self.root):
            reply=self.wire_check(scope)
            self.assertFalse(reply["ok"])
            self.assertIsNone(reply["data"])
        self.assertTrue(self.wire_check(scope)["ok"])


if __name__=="__main__":
    unittest.main(verbosity=2)
