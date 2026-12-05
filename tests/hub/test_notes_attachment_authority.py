"""Exercise actual JSON authority and attachment backend in disposable roots."""
import importlib.util,json,subprocess,tempfile
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
spec=importlib.util.spec_from_file_location("gate",ROOT/"scripts/notes/json_writer_authority.py")
gate=importlib.util.module_from_spec(spec);spec.loader.exec_module(gate)
fixtures=json.loads(subprocess.check_output(["node",str(ROOT/"tests/hub/notes_record_storage_oracle.cjs")]))
SVG=b'<svg xmlns="http://www.w3.org/2000/svg" width="10" height="10"><rect x="0" y="0" width="10" height="10" fill="#ff0000"/></svg>'
def refuse(fn,reason):
    try:fn()
    except gate.Rejected as e:assert str(e)==reason,(str(e),reason)
    else:raise AssertionError("expected "+reason)
def text(doc):return json.dumps(doc,ensure_ascii=False)+"\n"
with tempfile.TemporaryDirectory() as d:
    root=Path(d)
    doc=fixtures[-1]
    initial=gate.save(root,"ABSENT",text(doc))
    before=(root/gate.SOURCE).read_bytes()
    h=initial["sourceHash"]
    refuse(lambda:gate.import_attachment_candidate(root,"ABSENT","svg",SVG),"SOURCE_CHANGED")
    refuse(lambda:gate.import_attachment_candidate(root,h,"svg",b"invalid"),"MEDIA_REJECTED")
    assert not (root/"assets").exists()
    receipt=gate.import_attachment_candidate(root,h,"svg",SVG)
    ref=receipt["ref"]
    assert receipt=={"ref":"asset:"+gate.attachment_storage.sha(SVG)+".svg","sourceHash":h,"bytes":len(SVG)}
    assert gate.import_attachment_candidate(root,h,"svg",SVG)==receipt
    assert gate.resolve_attachment_candidate(root,ref)==SVG
    assert (root/gate.SOURCE).read_bytes()==before
    with gate.ownership(root):
        refuse(lambda:gate.import_attachment_candidate(root,h,"svg",SVG),"WRITER_BUSY")
        refuse(lambda:gate.resolve_attachment_candidate(root,ref),"WRITER_BUSY")
    doc["notes"][0]["body"]="![Diagram]("+ref+")"
    doc["notes"][0]["revision"]+=1
    doc["notes"][0]["updatedAtMs"]+=1
    saved=gate.save(root,h,text(doc),attachment_candidate=True)
    assert gate.load(root)["sourceHash"]==saved["sourceHash"]
    committed=(root/gate.SOURCE).read_bytes()
    missing=json.loads(text(doc))
    missing["notes"][0]["body"]="![Missing](asset:"+"0"*64+".svg)"
    refuse(lambda:gate.save(root,saved["sourceHash"],text(missing),attachment_candidate=True),"MISSING_ASSET")
    assert (root/gate.SOURCE).read_bytes()==committed
    (root/"assets"/ref[6:]).write_bytes(b"tampered")
    refuse(lambda:gate.save(root,saved["sourceHash"],text(doc),attachment_candidate=True),"ASSET_INTEGRITY")
    assert (root/gate.SOURCE).read_bytes()==committed
    gate.freeze_json(root,saved["sourceHash"])
    refuse(lambda:gate.resolve_attachment_candidate(root,ref),"JSON_AUTHORITY_LOCKED")
    refuse(lambda:gate.import_attachment_candidate(root,saved["sourceHash"],"svg",SVG),"JSON_AUTHORITY_LOCKED")
print("R1d3d actual authority: import receipt, dedup, CAS, lock, missing/tampered save rejection and freeze PASS")
