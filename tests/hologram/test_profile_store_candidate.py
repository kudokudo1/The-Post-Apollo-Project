#!/usr/bin/env python3
"""H2b real Linux filesystem and subprocess protocol, fixtures only."""
import copy
import fcntl
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

ROOT=Path(__file__).resolve().parents[2]
SCRIPT=ROOT/"scripts/hologram/profile_store_candidate.py"
sys.path.insert(0,str(SCRIPT.parent))
import profile_store_candidate as p


class StoreTest(unittest.TestCase):
    def setUp(self):
        self.temp=tempfile.TemporaryDirectory(prefix="hologram-h2b-")
        self.addCleanup(self.temp.cleanup)
        self.root=Path(self.temp.name)/"store"
        self.root.mkdir(mode=0o700)
        self.result=self.ok({"operation":"initialize"})
        self.initial=self.result

    def request(self,data,root=None):
        raw=data if type(data) is bytes else p.encode(data)
        result=subprocess.run([sys.executable,"-B",str(SCRIPT),"--fixture-root",str(root or self.root)],
                              input=raw,capture_output=True,check=False,timeout=10)
        self.assertIn(result.returncode,(0,2),result.stderr)
        decoded=json.loads(result.stdout)
        self.assertEqual(decoded["ok"],result.returncode==0)
        return decoded

    def ok(self,data,root=None):
        result=self.request(data,root)
        self.assertTrue(result["ok"],result)
        return result

    def bad(self,data,reason=None,root=None):
        result=self.request(data,root)
        self.assertFalse(result["ok"],result)
        if reason:
            self.assertEqual(result["reason"],reason)
        return result

    def token(self,result=None):
        result=result or self.result
        return {"expectedGeneration":result["state"]["generation"],
                "expectedStateSha256":result["stateSha256"]}

    def publish_request(self,domain,ident,draft,revision=None,**kwargs):
        return {"operation":"publish","domain":domain,"id":ident,
                "draft":draft,"expectedRevision":revision,**self.token(),**kwargs}

    def publish(self,domain,ident,draft,revision=None):
        self.result=self.ok(self.publish_request(domain,ident,draft,revision))
        return self.result["published"]

    def select(self,ref):
        self.result=self.ok({"operation":"select","ref":ref,**self.token()})

    def resolve(self):
        return self.ok({"operation":"resolve"})

    def color(self,red="#112233",version=2):
        draft=copy.deepcopy(p.seed_palette(version))
        draft["palette"]["red"]=red
        return draft

    def appearance(self,ref,ident="draft"):
        return {"version":1,"id":ident,"revision":0,"sections":{"color":ref}}

    def state_bytes(self):
        return (self.root/"state.json").read_bytes()

    def test_two_themes_edit_preview_switch_rollback_restart(self):
        self.assertEqual(self.resolve()["palette"],p.seed_palette(2))
        before=self.state_bytes()
        preview=self.ok({"operation":"preview","domain":"colors","draft":self.color("#aabbcc")})
        self.assertEqual(preview["draft"]["palette"]["red"],"#AABBCC")
        self.assertEqual(self.state_bytes(),before)
        warm=self.publish("colors","warm",self.color("#aabbcc"))
        cold=self.publish("colors","cold",self.color("#2244bb"))
        theme1=self.publish("appearance","work",self.appearance(warm))
        theme2=self.publish("appearance","study",self.appearance(cold))
        self.assertEqual(self.resolve()["palette"],p.seed_palette(2))
        self.select(theme1)
        self.assertEqual(self.resolve()["palette"]["palette"]["red"],"#AABBCC")
        self.select(theme2)
        self.assertEqual(self.resolve()["palette"]["palette"]["red"],"#2244BB")
        self.result=self.ok({"operation":"rollback",**self.token()})
        self.assertEqual(self.resolve()["appearanceRef"],theme1)
        edited=self.color("#ff2233")
        edited["id"]="warm"
        newer=self.publish("colors","warm",edited,1)
        # No silent rebase: exact color ref remains pinned to published theme.
        self.assertEqual(self.resolve()["colorRef"],warm)
        next_theme=self.publish("appearance","work",self.appearance(newer,"work"),1)
        self.assertEqual(self.resolve()["appearanceRef"],theme1)
        self.select(next_theme)
        self.assertEqual(self.resolve()["palette"]["palette"]["red"],"#FF2233")
        self.select(theme1)
        self.assertEqual(self.resolve()["palette"]["palette"]["red"],"#AABBCC")
        self.select(self.initial["state"]["activeAppearance"])
        self.assertEqual(self.resolve()["palette"],p.seed_palette(2))
        state=self.ok({"operation":"state"})
        self.assertEqual(state["state"]["profiles"]["colors"]["warm"],[warm,newer])
        self.assertEqual(self.ok({"operation":"open","ref":theme1})["document"]["sections"]["color"],warm)
        self.assertEqual(self.ok({"operation":"open","ref":warm})["document"]["id"],"warm")
        for ref in (warm,cold,newer,theme1,theme2,next_theme):
            path=self.root/"profiles"/ref["domain"]/ref["id"]/p.package_name(ref)
            self.assertTrue(path.is_file())
            self.assertEqual(p.digest(path.read_bytes()),ref["sha256"])
        self.assertEqual(len(state["original"]),3)
        self.assertEqual(self.ok({"operation":"open","ref":state["original"][0]})["document"],p.seed_palette(1))

    def test_legacy_color_stays_version_one_no_rose_upgrade(self):
        ref=self.publish("colors","legacy",self.color("#AAAAAA",1))
        theme=self.publish("appearance","legacy-theme",self.appearance(ref))
        self.select(theme)
        palette=self.resolve()["palette"]
        self.assertEqual(palette["version"],1)
        self.assertNotIn("rose",palette["palette"])

    def test_stale_generation_exact_digest_and_profile_revision(self):
        req=self.publish_request("colors","one",self.color())
        ref=self.publish("colors","one",self.color())
        self.bad(req,"STALE_STATE")
        old=self.state_bytes()
        draft=self.color("#CCDDFF")
        draft["id"]="one"
        self.bad(self.publish_request("colors","one",draft,0),"STALE_PROFILE")
        self.bad(self.publish_request("colors","one",draft,1,expectedStateSha256="f"*64),"STALE_STATE")
        self.bad(self.publish_request("colors","one",self.color(),1),"DRAFT_ID_MISMATCH")
        self.assertEqual(self.state_bytes(),old)
        self.assertEqual(self.ok({"operation":"open","ref":ref})["document"]["palette"]["red"],"#112233")

    def test_strict_raw_and_unsupported_sections_no_written_state(self):
        old=self.state_bytes()
        self.bad(b'{"operation":"state","operation":"resolve"}',"DUPLICATE_JSON_KEY")
        self.bad(b'{"operation":"preview","draft":{"palette":{"red":"#000000","red":"#111111"}}}',"DUPLICATE_JSON_KEY")
        self.bad(b'{"operation":NaN}',"INVALID_JSON_CONSTANT")
        self.bad(b' '*(p.MAX_REQUEST+1),"INVALID_JSON_SIZE")
        self.bad(b'{"operation":'+b'9'*5000+b'}',"INVALID_JSON")
        self.bad(self.publish_request("colors","../escape",self.color()),"INVALID_ID")
        self.bad(self.publish_request("colors",p.ORIGINAL,self.color()),"INVALID_ID")
        self.bad(self.publish_request("colors","bad",{**self.color(),"exec":"sh"}),"INVALID_DOCUMENT")
        self.bad(self.publish_request("appearance","bad",{
            "version":1,"id":"draft","revision":0,"sections":{"script":"x"}}),"UNSUPPORTED_APPEARANCE_SECTION")
        seed=self.ok({"operation":"state"})["original"][1]
        fake={**seed,"sha256":"f"*64}
        self.bad(self.publish_request("appearance","bad",self.appearance(fake)),"UNKNOWN_ORIGINAL_REFERENCE")
        self.bad(self.publish_request("widget","bad",self.color()),"UNSUPPORTED_PROFILE_DOMAIN")
        self.bad({"operation":"select","ref":seed,**self.token()},"INVALID_APPEARANCE_REFERENCE")
        self.assertEqual(self.state_bytes(),old)
        self.assertEqual(list((self.root/"profiles"/"colors").iterdir()),[])

    def test_symlink_executable_hardlink_and_corrupt_reference_refusal(self):
        other=Path(self.temp.name)/"outside";other.mkdir(mode=0o700)
        (self.root/"profiles"/"colors"/"unsafe").symlink_to(other)
        self.bad(self.publish_request("colors","unsafe",self.color()),"UNSAFE_OR_UNAVAILABLE_STORAGE")
        self.assertEqual(list(other.iterdir()),[])
        linked=Path(self.temp.name)/"linked-root"; linked.symlink_to(self.root)
        self.bad({"operation":"state"},"UNSAFE_OR_UNAVAILABLE_STORAGE",linked)
        ref=self.publish("colors","one",self.color())
        path=self.root/"profiles"/"colors"/"one"/p.package_name(ref)
        raw=path.read_bytes()
        path.chmod(0o700)
        self.bad({"operation":"state"},"UNSAFE_FILE")
        path.chmod(0o600)
        link=other/"hardlink";os.link(path,link)
        self.bad({"operation":"state"},"UNSAFE_FILE")
        link.unlink()
        path.write_bytes(b"corrupt")
        self.bad({"operation":"state"},"PACKAGE_DIGEST_MISMATCH")
        path.write_bytes(raw)
        path.unlink()
        self.bad({"operation":"state"},"MISSING_PACKAGE")

    def test_single_writer_and_state_corruption(self):
        with open(self.root/"owner.lock","rb+") as lock:
            fcntl.flock(lock,fcntl.LOCK_EX)
            self.bad({"operation":"state"},"OWNER_BUSY")
        self.ok({"operation":"state"})
        self.bad({"operation":"initialize"},"OWNER_ALREADY_INITIALIZED")
        (self.root/"state.json").write_bytes(b'{"format":1,"format":1}')
        self.bad({"operation":"state"},"DUPLICATE_JSON_KEY")

    def test_post_replace_failure_means_unknown_then_explicit_readback(self):
        ref=self.publish("colors","warm",self.color())
        theme=self.publish("appearance","work",self.appearance(ref))
        req={"operation":"select","ref":theme,**self.token()}
        real_fsync=os.fsync
        with patch.object(p.os,"fsync",side_effect=lambda fd:
                (_ for _ in ()).throw(OSError("dir sync")) if os.path.isdir(f"/proc/self/fd/{fd}")
                else real_fsync(fd)):
            with self.assertRaisesRegex(p.Rejected,"OUTCOME_UNKNOWN_READ_STATE"):
                p.run(str(self.root),req)
        observed=self.ok({"operation":"state"})
        self.assertEqual(observed["state"]["activeAppearance"],theme)
        self.bad(req,"STALE_STATE") # no blind duplicate after uncertain outcome

    def test_failed_publication_never_admits_orphan_and_retry_exact(self):
        req=self.publish_request("colors","new",self.color())
        before=self.state_bytes()
        with patch.object(p,"state_write",side_effect=OSError("injected failure before state commit")):
            with self.assertRaises(OSError):
                p.run(str(self.root),req)
        self.assertEqual(self.state_bytes(),before)
        paths=list((self.root/"profiles"/"colors"/"new").glob("*.json"))
        self.assertEqual(len(paths),1)
        self.assertNotIn("new",self.ok({"operation":"state"})["state"]["profiles"]["colors"])
        self.result=self.ok(req)
        self.assertEqual(len(list((self.root/"profiles"/"colors"/"new").glob("*.json"))),1)
        self.assertEqual(self.result["published"]["sha256"],p.digest(paths[0].read_bytes()))


class PaletteParity(unittest.TestCase):
    def test_canonical_h2a_policy_parity(self):
        policy=ROOT/"services/hologram/PalettePolicy.js"
        one=p.seed_palette(1);two=p.seed_palette(2)
        lower=copy.deepcopy(two);lower["palette"]["red"]="#abcdef"
        bad=copy.deepcopy(two);bad["palette"]["red"]="url(file:secret)"
        extra=copy.deepcopy(two);extra["palette"]["other"]="#000000"
        matrix=[one,two,lower,bad,extra,{**two,"id":"../x"},{**two,"revision":-1},
                {**two,"version":9},{**two,"exec":"sh"},None]
        script=r"""const fs=require('node:fs'), vm=require('node:vm');
const c=vm.createContext({});
vm.runInContext(fs.readFileSync(process.argv[1],'utf8').replace(/^\.pragma library\s*/,''),c);
const all=JSON.parse(fs.readFileSync(0,'utf8'));
console.log(JSON.stringify(all.map(x=>c.normalize(x))));"""
        # Use exact existing JS policy, not a second hand-written expected matrix.
        expected=json.loads(subprocess.check_output(["node","-e",script,str(policy)],input=p.encode(matrix)))
        actual=[]
        for value in matrix:
            try:
                actual.append({"ok":True,"document":p.normalize_color(value)})
            except p.Rejected as exc:
                actual.append({"ok":False,"reason":str(exc)})
        self.assertEqual(actual,expected)


if __name__=="__main__":
    unittest.main(verbosity=2)
