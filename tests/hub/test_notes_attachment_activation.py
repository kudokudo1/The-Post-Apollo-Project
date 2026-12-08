"""Offline activation candidate: preflight, backup custody and exact review."""
import base64,importlib.util,json,os,subprocess,tempfile
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
spec=importlib.util.spec_from_file_location("gate",ROOT/"scripts/notes/json_writer_authority.py")
gate=importlib.util.module_from_spec(spec);spec.loader.exec_module(gate)
SVG=b'<svg xmlns="http://www.w3.org/2000/svg" width="10" height="10"><rect x="0" y="0" width="10" height="10" fill="#ff0000"/></svg>'
OTHER=SVG.replace(b"#ff0000",b"#00ff00")
fixtures=json.loads(subprocess.check_output(["node",str(ROOT/"tests/hub/notes_record_storage_oracle.cjs")]))
def refuse(fn,reason):
    try: fn()
    except gate.Rejected as e: assert str(e)==reason,(str(e),reason)
    else: raise AssertionError("expected "+reason)
def setup(root):
    doc=json.loads(json.dumps(fixtures[-1]))
    h=gate.save(root,"ABSENT",json.dumps(doc))["sourceHash"]
    ref=gate.import_attachment_candidate(root,h,"svg",SVG)["ref"]
    doc["notes"][0]["body"]="![Diagram]("+ref+")"
    h=gate.save(root,h,json.dumps(doc))["sourceHash"]
    return h,ref,doc
with tempfile.TemporaryDirectory() as d:
    root=Path(d)
    refuse(lambda:gate.inspect_strict_attachment_candidate(root,"ABSENT"),"AUTHORITY_NOT_INITIALIZED")
    assert not list(root.iterdir())
    h,ref,doc=setup(root)
    original=(root/gate.SOURCE).read_bytes()
    info=gate.inspect_strict_attachment_candidate(root,h)
    assert info=={"sourceHash":h,"attachmentPolicy":"legacy","notes":len(doc["notes"]),"references":1,"assets":1,"assetBytes":len(SVG)},info
    assert not (root/gate.ACTIVATION_BACKUP).exists()
    refuse(lambda:gate.activate_from_backup_candidate(root,h,"0"*64),"BACKUP_REQUIRED")
    receipt=gate.prepare_attachment_backup_candidate(root,h)
    path=root/gate.ACTIVATION_BACKUP
    raw=path.read_bytes()
    assert receipt=={"sourceHash":h,"backupHash":gate.digest(raw),"backupBytes":len(raw)}
    assert path.stat().st_mode&0o777==0o600 and path.stat().st_nlink==1
    snapshot=json.loads(raw)
    assert base64.b64decode(snapshot["source"],validate=True)==original
    assert base64.b64decode(snapshot["owner"],validate=True)==gate.JSON_OWNER
    assert set(snapshot["assets"])=={ref[6:]}
    assert base64.b64decode(snapshot["assets"][ref[6:]],validate=True)==SVG
    refuse(lambda:gate.prepare_attachment_backup_candidate(root,h),"BACKUP_ALREADY_EXISTS")
    refuse(lambda:gate.activate_from_backup_candidate(root,h,"0"*64),"BACKUP_CHANGED")
    refuse(lambda:gate.activate_from_backup_candidate(root,"ABSENT",receipt["backupHash"]),"SOURCE_CHANGED")
    with gate.ownership(root):
        refuse(lambda:gate.activate_from_backup_candidate(root,h,receipt["backupHash"]),"WRITER_BUSY")
    assert gate.activate_from_backup_candidate(root,h,receipt["backupHash"])=={"sourceHash":h,"attachmentPolicy":"strict","backupHash":receipt["backupHash"]}
    assert (root/gate.SOURCE).read_bytes()==original and path.read_bytes()==raw
    assert (root/gate.OWNER).read_bytes()==gate.STRICT_OWNER
    assert gate.inspect_strict_attachment_candidate(root,h)["attachmentPolicy"]=="strict"
    refuse(lambda:gate.activate_from_backup_candidate(root,h,receipt["backupHash"]),"ATTACHMENT_ALREADY_STRICT")
    print("R1d5 preflight, exact private backup, confirmation, activation and repeat refusal PASS")
with tempfile.TemporaryDirectory() as d:
    root=Path(d);h,ref,doc=setup(root)
    receipt=gate.prepare_attachment_backup_candidate(root,h)
    gate.import_attachment_candidate(root,h,"svg",OTHER)
    refuse(lambda:gate.activate_from_backup_candidate(root,h,receipt["backupHash"]),"ACTIVATION_REVIEW_CHANGED")
    assert (root/gate.OWNER).read_bytes()==gate.JSON_OWNER
    print("R1d5 changed asset inventory with unchanged notebook hash rejected PASS")
with tempfile.TemporaryDirectory() as d:
    root=Path(d);h,ref,doc=setup(root)
    path=root/gate.ACTIVATION_BACKUP
    path.write_bytes(b'{"partial":');path.chmod(0o600)
    refuse(lambda:gate.prepare_attachment_backup_candidate(root,h),"BACKUP_ALREADY_EXISTS")
    refuse(lambda:gate.activate_from_backup_candidate(root,h,gate.digest(path.read_bytes())),"ACTIVATION_REVIEW_CHANGED")
    assert path.read_bytes()==b'{"partial":'
    assert (root/gate.OWNER).read_bytes()==gate.JSON_OWNER
    print("R1d5 incomplete backup is preserved and cannot activate PASS")
with tempfile.TemporaryDirectory() as d:
    root=Path(d);h,ref,doc=setup(root)
    # Correctly named but unsupported media must fail preflight even if unreferenced.
    raw=b"not an image"
    path=root/"assets"/(gate.digest(raw)+".svg")
    path.write_bytes(raw);path.chmod(0o600)
    refuse(lambda:gate.inspect_strict_attachment_candidate(root,h),"MEDIA_REJECTED")
    refuse(lambda:gate.prepare_attachment_backup_candidate(root,h),"MEDIA_REJECTED")
    assert not (root/gate.ACTIVATION_BACKUP).exists()
    print("R1d5 unreferenced invalid media blocks activation PASS")
