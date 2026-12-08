"""Actual publication crash checkpoints and recovery under the JSON authority."""
import importlib.util
import json
import os
from pathlib import Path
import subprocess
import tempfile

ROOT=Path(__file__).resolve().parents[2]
spec=importlib.util.spec_from_file_location("gate",ROOT/"scripts/notes/json_writer_authority.py")
gate=importlib.util.module_from_spec(spec);spec.loader.exec_module(gate)
storage=gate.attachment_storage
SVG=b'<svg xmlns="http://www.w3.org/2000/svg" width="10" height="10"><rect x="0" y="0" width="10" height="10" fill="#ff0000"/></svg>'
OTHER=SVG.replace(b"#ff0000",b"#00ff00")
fixtures=json.loads(subprocess.check_output(["node",str(ROOT/"tests/hub/notes_record_storage_oracle.cjs")]))
def refuse(fn,reason):
    try: fn()
    except gate.Rejected as e: assert str(e)==reason,(str(e),reason)
    else: raise AssertionError("expected "+reason)
def setup(root):
    h=gate.save(root,"ABSENT",json.dumps(fixtures[-1],ensure_ascii=False)+"\n")["sourceHash"]
    existing=gate.import_attachment_candidate(root,h,"svg",OTHER)["ref"]
    return h,existing,(root/gate.SOURCE).read_bytes()
def crash(root,phase):
    pid=os.fork()
    if pid==0:
        try:
            with gate.ownership(root):
                storage.publish_locked(root,"svg",SVG,gate.attachment_media.validate,
                    checkpoint=lambda at:os._exit(73) if at==phase else None)
        except BaseException:
            os._exit(74)
        os._exit(75)
    _,status=os.waitpid(pid,0)
    assert os.WIFEXITED(status) and os.WEXITSTATUS(status)==73,status
def stages(root):
    return sorted((root/"assets").glob(".stage-*"))
for phase in ("staged","published"):
    with tempfile.TemporaryDirectory() as d:
        root=Path(d);h,existing,before=setup(root)
        crash(root,phase)
        ref="asset:"+storage.sha(SVG)+".svg"
        final=root/"assets"/ref[6:]
        assert len(stages(root))==1
        assert final.exists()==(phase=="published")
        refuse(lambda:gate.import_attachment_candidate(root,h,"svg",SVG),"RECOVERY_REQUIRED")
        refuse(lambda:gate.recover_attachment_candidate(root,"ABSENT"),"SOURCE_CHANGED")
        with gate.ownership(root):
            refuse(lambda:gate.recover_attachment_candidate(root,h),"WRITER_BUSY")
        assert len(stages(root))==1
        assert gate.recover_attachment_candidate(root,h)=={"removedStages":1}
        assert not stages(root)
        assert final.exists()==(phase=="published")
        assert gate.resolve_attachment_candidate(root,existing)==OTHER
        if phase=="published":
            assert final.stat().st_nlink==1
            assert gate.resolve_attachment_candidate(root,ref)==SVG
        assert gate.recover_attachment_candidate(root,h)=={"removedStages":0}
        assert (root/gate.SOURCE).read_bytes()==before
        print("actual process death at "+phase+": recovery preserves published bytes PASS")
with tempfile.TemporaryDirectory() as d:
    root=Path(d);h,existing,before=setup(root)
    crash(root,"published")
    published=root/"assets"/existing[6:]
    published.write_bytes(b"corrupted")
    prior={p.name:p.read_bytes() for p in (root/"assets").iterdir()}
    refuse(lambda:gate.recover_attachment_candidate(root,h),"ASSET_INTEGRITY")
    assert {p.name:p.read_bytes() for p in (root/"assets").iterdir()}==prior
    assert (root/gate.SOURCE).read_bytes()==before
    print("corrupted published inventory: no stage deletion PASS")
with tempfile.TemporaryDirectory() as d:
    root=Path(d);h,existing,before=setup(root)
    crash(root,"staged")
    external=root/"external";os.link(stages(root)[0],external)
    refuse(lambda:gate.recover_attachment_candidate(root,h),"UNSAFE_ASSET")
    assert len(stages(root))==1 and external.exists()
    external.unlink()
    (root/"assets"/"unknown").write_bytes(b"unknown")
    refuse(lambda:gate.recover_attachment_candidate(root,h),"UNKNOWN_ENTRY")
    assert len(stages(root))==1
    assert (root/gate.SOURCE).read_bytes()==before
    print("unknown inventory and external hard links: fail closed PASS")
print("R1d4 actual attachment publication crash recovery PASS")
