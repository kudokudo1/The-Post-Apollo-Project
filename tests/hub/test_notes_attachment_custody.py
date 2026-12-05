#!/usr/bin/env python3
"""R1d1 synthetic attachment custody checks, including real process interruption."""
import json
import os
from pathlib import Path
import tempfile
import notes_attachment_custody_fixture as a

def fixture():
    temp = tempfile.TemporaryDirectory(prefix="pa-notes-r1d1-",dir="/tmp")
    root=Path(temp.name)
    marker=root/"fixture.marker"
    marker.write_text(a.MARKER)
    marker.chmod(0o600)
    return temp,root

def refuse(fn,reason):
    try: fn()
    except (a.Refused,a.authority.Rejected) as exc:
        assert str(exc)==reason,(str(exc),reason)
    else: raise AssertionError("expected "+reason)

def dedup(root):
    raw=b"synthetic image bytes"
    ref=a.put(root,"png",raw)
    assert a.put(root,"png",raw)==ref
    assert a.resolve(root,ref)==raw
    assert len(list((root/"assets").iterdir()))==1
    assert a.inspect_references(root,[ref,ref])["unreferenced"]==[]
    assert a.inspect_references(root,[ref])["unreferenced"]==[]
    assert a.inspect_references(root,[])["unreferenced"]==[ref[6:]]
    assert a.resolve(root,ref)==raw
    missing="asset:"+"0"*64+".svg"
    assert a.inspect_references(root,[missing])["missing"]==[missing[6:]]

def interrupted(root,point):
    raw=b"synthetic crash fixture"
    ref="asset:"+a.digest(raw)+".svg"
    pid=os.fork()
    if pid==0:
        a.put(root,"svg",raw,lambda where:os._exit(73) if where==point else None)
        os._exit(99)
    _,status=os.waitpid(pid,0)
    assert os.WIFEXITED(status) and os.WEXITSTATUS(status)==73
    result=a.recover_staging(root)
    assert result=={"stagingRemoved":1,"published":int(point=="published")}
    if point=="staged": refuse(lambda:a.resolve(root,ref),"MISSING_ASSET")
    else: assert a.resolve(root,ref)==raw
    assert a.put(root,"svg",raw)==ref
    assert a.resolve(root,ref)==raw

def tamper(root):
    ref=a.put(root,"png",b"original")
    target=root/"assets"/ref[6:]
    target.write_bytes(b"altered!")
    refuse(lambda:a.resolve(root,ref),"ASSET_INTEGRITY")
    refuse(lambda:a.put(root,"png",b"original"),"ASSET_INTEGRITY")
    assert target.read_bytes()==b"altered!"

def limits(root):
    refuse(lambda:a.put(root,"exe",b"x"),"ASSET_INPUT")
    refuse(lambda:a.put(root,"png",b"x"*(a.MAX_BYTES+1)),"ASSET_INPUT")
    refuse(lambda:a.resolve(root,"asset:../private"),"INVALID_REF")
    for i in range(a.MAX_ASSETS):
        a.put(root,"png",str(i).encode())
    refuse(lambda:a.put(root,"png",b"overflow"),"CAPACITY")

def authority(root):
    a.authority.load(root)
    with a.authority.ownership(root):
        refuse(lambda:a.put(root,"png",b"fixture"),"WRITER_BUSY")
    a.authority.freeze_json(root,"ABSENT")
    refuse(lambda:a.put(root,"png",b"fixture"),"JSON_AUTHORITY_LOCKED")
    assert not (root/a.authority.SOURCE).exists()

def unsafe(root):
    (root/"assets").symlink_to("/tmp")
    try: a.put(root,"png",b"fixture")
    except OSError: pass
    else: raise AssertionError("symlink directory admitted")
    (root/"assets").unlink()
    ref=a.put(root,"png",b"fixture")
    target=root/"assets"/ref[6:]
    target.unlink()
    target.symlink_to("/dev/null")
    try: a.resolve(root,ref)
    except OSError: pass
    else: raise AssertionError("symlink asset admitted")

results={}
for name,fn in [("dedup_reference_retention",dedup),("death_before_publish",lambda r:interrupted(r,"staged")),("death_after_publish",lambda r:interrupted(r,"published")),("tamper_no_overwrite",tamper),("bounded_input_and_inventory",limits),("writer_lock_and_freeze",authority),("unsafe_paths",unsafe)]:
    t,r=fixture()
    try:
        fn(r)
        results[name]={"pass":True}
    except Exception as exc:
        results[name]={"pass":False,"error":repr(exc)}
    finally: t.cleanup()
print(json.dumps(results,indent=2))
raise SystemExit(0 if all(v["pass"] for v in results.values()) else 1)
