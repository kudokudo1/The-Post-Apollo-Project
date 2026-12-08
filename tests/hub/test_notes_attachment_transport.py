"""Run the actual isolated Python authority request interface."""
import base64,json,subprocess,sys,tempfile
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
SCRIPT=ROOT/"scripts/notes/json_writer_authority.py"
SVG=b'<svg xmlns="http://www.w3.org/2000/svg" width="10" height="10"><rect x="0" y="0" width="10" height="10" fill="#ff0000"/></svg>'
def call(root,op,expected,source,token="42"):
    frame={"id":token,"op":op,"expected":expected,"source":source}
    proc=subprocess.run([sys.executable,"-I","-B",str(SCRIPT),str(root)],input=json.dumps(frame)+"\n",text=True,capture_output=True,timeout=10,check=True)
    reply=json.loads(proc.stdout)
    assert reply["id"]==token and reply["op"]==op
    return reply
payload={"kind":"svg","base64":base64.b64encode(SVG).decode()}
with tempfile.TemporaryDirectory(prefix="pa-notes-r1d3e-",dir="/tmp") as d:
    root=Path(d)
    assert call(root,"attachment_import","ABSENT",payload)["error"]=="ATTACHMENT_TRANSPORT_DISABLED"
    assert not (root/"assets").exists()
    marker=root/"attachment-transport.fixture";marker.write_bytes(b"R1d3e disposable transport\n");marker.chmod(0o600)
    assert call(root,"load",None,None)["data"]["sourceHash"]=="ABSENT"
    r=call(root,"attachment_import","ABSENT",payload)
    assert r["ok"],r
    ref=r["data"]["ref"]
    selected=root/"selected.svg";selected.write_bytes(SVG)
    assert call(root,"attachment_select","ABSENT",selected.as_uri())["data"]==r["data"]
    assert call(root,"attachment_select","ABSENT","https://example.com/image.svg")["error"]=="LOCAL_FILE_REQUIRED"
    assert call(root,"attachment_select","ABSENT",(root/"missing.svg").as_uri())["error"]=="MISSING_ASSET"
    assert r["data"]["bytes"]==len(SVG) and r["data"]["sourceHash"]=="ABSENT"
    assert call(root,"attachment_import","ABSENT",payload)["data"]==r["data"]
    r=call(root,"attachment_resolve",None,ref,"43")
    assert r["ok"] and base64.b64decode(r["data"]["base64"])==SVG and r["data"]["ref"]==ref
    assert call(root,"attachment_resolve",None,"file:///etc/passwd")["error"]=="INVALID_REF"
    assert call(root,"attachment_import","ABSENT",{"kind":"svg","base64":"!"})["error"]=="INVALID_ATTACHMENT_FRAME"
    doc=json.loads(subprocess.check_output(["node",str(ROOT/"tests/hub/notes_record_storage_oracle.cjs")]))[-1]
    doc["notes"][0]["body"]="![Diagram]("+ref+")"
    r=call(root,"attachment_save","ABSENT",json.dumps(doc))
    assert r["ok"],r
    source_hash=r["data"]["sourceHash"]
    before=(root/"apollo-hub-notes-v1.json").read_bytes()
    doc["notes"][0]["body"]="![Missing](asset:"+"0"*64+".svg)"
    assert call(root,"attachment_save",source_hash,json.dumps(doc))["error"]=="MISSING_ASSET"
    assert (root/"apollo-hub-notes-v1.json").read_bytes()==before
    assert call(root,"save",source_hash,json.dumps(doc))["error"]=="MISSING_ASSET"
    assert (root/"apollo-hub-notes-v1.json").read_bytes()==before
    doc["notes"][0]["body"]="![Diagram]("+ref+")\n![Duplicate]("+ref+")"
    r=call(root,"save",source_hash,json.dumps(doc))
    assert r["ok"],r
    source_hash=r["data"]["sourceHash"]
    before=(root/"apollo-hub-notes-v1.json").read_bytes()
    (root/"assets"/ref[6:]).write_bytes(b"corrupt")
    assert call(root,"save",source_hash,json.dumps(doc))["error"]=="ASSET_INTEGRITY"
    assert (root/"apollo-hub-notes-v1.json").read_bytes()==before
    marker.unlink()
    assert call(root,"attachment_resolve",None,ref)["error"]=="ATTACHMENT_TRANSPORT_DISABLED"
print("R1d3e isolated subprocess transport: correlation, receipts, disabled gate and guarded save PASS")

print("R1d4 ordinary subprocess save: missing and corrupt attachment rejection, valid duplicate PASS")

with tempfile.TemporaryDirectory(prefix="pa-notes-r1d3e-",dir="/tmp") as d:
    root=Path(d)
    assert call(root,"attachment_inspect","ABSENT",None)["error"]=="ATTACHMENT_TRANSPORT_DISABLED"
    marker=root/"attachment-transport.fixture";marker.write_bytes(b"R1d3e disposable transport\n");marker.chmod(0o600)
    r=call(root,"attachment_import","ABSENT",payload)
    assert r["ok"],r
    published=root/"assets"/r["data"]["ref"][6:]
    doc=json.loads(subprocess.check_output(["node",str(ROOT/"tests/hub/notes_record_storage_oracle.cjs")]))[-1]
    saved=call(root,"save","ABSENT",json.dumps(doc))
    assert saved["ok"],saved
    h=saved["data"]["sourceHash"]
    original=(root/"apollo-hub-notes-v1.json").read_bytes()
    stage=root/"assets"/(".stage-"+"a"*32)
    stage.write_bytes(b"interrupted");stage.chmod(0o600)
    review=call(root,"attachment_inspect",h,None)["data"]
    assert review["stages"]==1 and review["sourceHash"]==h
    assert stage.read_bytes()==b"interrupted"
    assert call(root,"attachment_recover",h,None)["error"]=="INVALID_ATTACHMENT_FRAME"
    assert call(root,"attachment_recover","ABSENT",review["reviewHash"])["error"]=="SOURCE_CHANGED"
    stage.write_bytes(b"changed interrupted data")
    assert call(root,"attachment_recover",h,review["reviewHash"])["error"]=="RECOVERY_REVIEW_CHANGED"
    assert stage.exists()
    review=call(root,"attachment_inspect",h,None)["data"]
    result=call(root,"attachment_recover",h,review["reviewHash"])
    assert result["ok"] and result["data"]=={"sourceHash":h,"reviewHash":review["reviewHash"],"removedStages":1},result
    assert not stage.exists() and published.read_bytes()==SVG
    assert (root/"apollo-hub-notes-v1.json").read_bytes()==original
    assert call(root,"attachment_recover",h,review["reviewHash"])["error"]=="RECOVERY_REVIEW_CHANGED"
    assert call(root,"attachment_inspect",h,None)["data"]["stages"]==0
print("R1d4 recovery transport: disabled gate, read-only inspection, stale source and review, confirmed cleanup and replay rejection PASS")

with tempfile.TemporaryDirectory(prefix="pa-notes-r1d3e-",dir="/tmp") as d:
    root=Path(d)
    for op,value in (("attachment_preflight",None),("attachment_backup",None),("attachment_activate","0"*64)):
        assert call(root,op,"ABSENT",value)["error"]=="ATTACHMENT_TRANSPORT_DISABLED"
    assert not list(root.iterdir())
    marker=root/"attachment-transport.fixture";marker.write_bytes(b"R1d3e disposable transport\n");marker.chmod(0o600)
    assert call(root,"load",None,None)["ok"]
    info=call(root,"attachment_preflight","ABSENT",None)["data"]
    assert info["attachmentPolicy"]=="legacy" and info["notes"]==0
    assert call(root,"attachment_activate","ABSENT","0"*64)["error"]=="BACKUP_REQUIRED"
    assert call(root,"attachment_backup","ABSENT",{})["error"]=="INVALID_ATTACHMENT_FRAME"
    receipt=call(root,"attachment_backup","ABSENT",None)["data"]
    assert receipt["backupBytes"]>0
    assert call(root,"attachment_activate","ABSENT","0"*64)["error"]=="BACKUP_CHANGED"
    result=call(root,"attachment_activate","ABSENT",receipt["backupHash"])
    assert result["ok"] and result["data"]["attachmentPolicy"]=="strict",result
    assert call(root,"attachment_preflight","ABSENT",None)["data"]["attachmentPolicy"]=="strict"
    assert call(root,"attachment_activate","ABSENT",receipt["backupHash"])["error"]=="ATTACHMENT_ALREADY_STRICT"
print("R1d6 actual activation transport: disabled gate, explicit backup, hash confirmation, persisted strict policy PASS")
