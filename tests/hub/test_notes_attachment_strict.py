"""Strict attachment ownership transition and ordinary save across subprocesses."""
import importlib.util,json,subprocess,sys,tempfile
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
SCRIPT=ROOT/"scripts/notes/json_writer_authority.py"
spec=importlib.util.spec_from_file_location("gate",SCRIPT)
gate=importlib.util.module_from_spec(spec);spec.loader.exec_module(gate)
SVG=b'<svg xmlns="http://www.w3.org/2000/svg" width="10" height="10"><rect x="0" y="0" width="10" height="10" fill="#ff0000"/></svg>'
fixtures=json.loads(subprocess.check_output(["node",str(ROOT/"tests/hub/notes_record_storage_oracle.cjs")]))
def refuse(fn,reason):
    try: fn()
    except gate.Rejected as e: assert str(e)==reason,(str(e),reason)
    else: raise AssertionError("expected "+reason)
def call(root,op,expected,source):
    frame={"id":"42","op":op,"expected":expected,"source":source}
    p=subprocess.run([sys.executable,"-I","-B",str(SCRIPT),str(root)],input=json.dumps(frame)+"\n",text=True,capture_output=True,timeout=10,check=True)
    r=json.loads(p.stdout)
    assert r["id"]=="42" and r["op"]==op,r
    return r
def document(): return json.loads(json.dumps(fixtures[-1]))
with tempfile.TemporaryDirectory() as d:
    root=Path(d);doc=document()
    h=gate.save(root,"ABSENT",json.dumps(doc))["sourceHash"]
    ref=gate.import_attachment_candidate(root,h,"svg",SVG)["ref"]
    doc["notes"][0]["body"]="![Diagram]("+ref+")"
    h=gate.save(root,h,json.dumps(doc))["sourceHash"]
    original=(root/gate.SOURCE).read_bytes()
    refuse(lambda:gate.admit_strict_attachment_candidate(root,"ABSENT"),"SOURCE_CHANGED")
    assert (root/gate.OWNER).read_bytes()==gate.JSON_OWNER
    with gate.ownership(root):
        refuse(lambda:gate.admit_strict_attachment_candidate(root,h),"WRITER_BUSY")
    assert gate.admit_strict_attachment_candidate(root,h)=={"sourceHash":h,"attachmentPolicy":"strict"}
    assert gate.admit_strict_attachment_candidate(root,h)=={"sourceHash":h,"attachmentPolicy":"strict"}
    assert (root/gate.OWNER).read_bytes()==gate.STRICT_OWNER
    assert (root/gate.SOURCE).read_bytes()==original
    assert call(root,"load",None,None)["data"]["sourceHash"]==h
    asset=root/"assets"/ref[6:]
    asset.unlink()
    assert call(root,"save",h,json.dumps(doc))["error"]=="MISSING_ASSET"
    assert (root/gate.SOURCE).read_bytes()==original
    assert (root/gate.OWNER).read_bytes()==gate.STRICT_OWNER
    # Explicit restoration of identical bytes permits saving again.
    assert gate.import_attachment_candidate(root,h,"svg",SVG)["ref"]==ref
    assert call(root,"save",h,json.dumps(doc))["ok"]
    refuse(lambda:gate.freeze_json(root,h),"ATTACHMENT_MIGRATION_NOT_READY")
    assert (root/gate.OWNER).read_bytes()==gate.STRICT_OWNER
    print("R1d4 strict policy persists across subprocesses; missing asset rejected; exact restoration PASS")
with tempfile.TemporaryDirectory() as d:
    root=Path(d);doc=document()
    missing="asset:"+"0"*64+".svg"
    # Simulate a pre-upgrade notebook containing literal reserved syntax.
    gate.load(root)
    doc["notes"][0]["body"]="Example: "+missing
    raw=json.dumps(doc).encode()
    gate.migration.legacy(raw)
    gate.migration.exclusive(root/gate.SOURCE,raw)
    h=gate.digest(raw)
    assert call(root,"save",h,json.dumps(doc))["ok"]
    refuse(lambda:gate.admit_strict_attachment_candidate(root,h),"MISSING_ASSET")
    assert (root/gate.OWNER).read_bytes()==gate.JSON_OWNER
    assert (root/gate.SOURCE).read_bytes()==raw
    doc["notes"][0]["body"]="Example: "+missing+" "+missing
    assert call(root,"save",h,json.dumps(doc))["error"]=="MISSING_ASSET"
    assert (root/gate.SOURCE).read_bytes()==raw
    print("R1d4 legacy literal retained; strict admission and additional missing occurrence rejected PASS")
