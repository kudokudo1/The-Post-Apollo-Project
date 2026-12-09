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

# Kill the actual backup operation during its exclusive write. The injected
# writer uses the same exclusive creation and durability primitives but writes
# only a prefix before exiting. No cleanup handler runs in the child.
with tempfile.TemporaryDirectory() as d:
    root=Path(d);h,ref,doc=setup(root)
    before=(root/gate.SOURCE).read_bytes()
    pid=os.fork()
    if pid==0:
        real_exclusive=gate.migration.exclusive
        def interrupted(path,raw):
            if path.name!=gate.ACTIVATION_BACKUP:
                return real_exclusive(path,raw)
            real_exclusive(path,raw[:len(raw)//2])
            os._exit(73)
        gate.migration.exclusive=interrupted
        try:
            gate.prepare_attachment_backup_candidate(root,h)
        except BaseException:
            os._exit(74)
        os._exit(75)
    _,status=os.waitpid(pid,0)
    assert os.WIFEXITED(status) and os.WEXITSTATUS(status)==73,status
    path=root/gate.ACTIVATION_BACKUP
    partial=path.read_bytes()
    assert partial and (root/gate.SOURCE).read_bytes()==before
    assert (root/gate.OWNER).read_bytes()==gate.JSON_OWNER
    refuse(lambda:gate.prepare_attachment_backup_candidate(root,h),"BACKUP_ALREADY_EXISTS")
    refuse(lambda:gate.activate_from_backup_candidate(root,h,gate.digest(partial)),"ACTIVATION_REVIEW_CHANGED")
    assert path.read_bytes()==partial
    assert gate.resolve_attachment_candidate(root,ref)==SVG
    print("R1d5 actual backup worker death with durable partial write: safe refusal PASS")

# Reconstruct in a fresh disposable directory, never over an existing notebook.
with tempfile.TemporaryDirectory() as d:
    base=Path(d);root=base/"original";root.mkdir();restored=base/"restored";restored.mkdir()
    h,ref,doc=setup(root)
    extra=gate.import_attachment_candidate(root,h,"svg",OTHER)["ref"]
    receipt=gate.prepare_attachment_backup_candidate(root,h)
    raw=(root/gate.ACTIVATION_BACKUP).read_bytes()
    assert gate.digest(raw)==receipt["backupHash"]
    snapshot=json.loads(raw)
    source=base64.b64decode(snapshot["source"],validate=True)
    assert gate.digest(source)==h
    assert base64.b64decode(snapshot["owner"],validate=True)==gate.JSON_OWNER
    gate.load(restored)
    for name,encoded in snapshot["assets"].items():
        data=base64.b64decode(encoded,validate=True)
        assert gate.attachment_storage.NAME.fullmatch(name)
        result=gate.import_attachment_candidate(restored,"ABSENT",name.rsplit(".",1)[1],data)
        assert result["ref"]=="asset:"+name
    assert gate.save(restored,"ABSENT",source.decode("utf-8"))["sourceHash"]==h
    assert (restored/gate.SOURCE).read_bytes()==(root/gate.SOURCE).read_bytes()
    assert gate.resolve_attachment_candidate(restored,ref)==SVG
    assert gate.resolve_attachment_candidate(restored,extra)==OTHER
    assert gate.inspect_strict_attachment_candidate(restored,h)==gate.inspect_strict_attachment_candidate(root,h)
    assert (root/gate.ACTIVATION_BACKUP).read_bytes()==raw
    print("R1d5 disposable restoration: exact notebook and referenced/unreferenced asset reconstruction PASS")

# Exercise production-shaped dispatch directly, without enabling the CLI.
with tempfile.TemporaryDirectory() as d:
    root=Path(d)
    def dispatch(op,expected,source=None):
        return gate.production_attachment_dispatch(root,{"op":op,"expected":expected,"source":source})
    refuse(lambda:dispatch("attachment_preflight","ABSENT"),"AUTHORITY_NOT_INITIALIZED")
    assert not list(root.iterdir())
    h,ref,doc=setup(root)
    selected=root/"selected.svg";selected.write_bytes(OTHER)
    assert gate.load(root,include_policy=True)["attachmentPolicy"]=="legacy"
    refuse(lambda:dispatch("attachment_select",h,selected.as_uri()),"ATTACHMENT_NOT_ACTIVATED")
    refuse(lambda:dispatch("attachment_resolve",None,ref),"ATTACHMENT_NOT_ACTIVATED")
    refuse(lambda:dispatch("attachment_recover",h,"0"*64),"ATTACHMENT_NOT_ACTIVATED")
    assert dispatch("attachment_preflight",h)["attachmentPolicy"]=="legacy"
    receipt=dispatch("attachment_backup",h)
    assert dispatch("attachment_activate",h,receipt["backupHash"])["attachmentPolicy"]=="strict"
    # New authority process must rediscover policy from the durable marker.
    frame={"id":"1","op":"load","expected":None,"source":None}
    import sys
    proc=subprocess.run([sys.executable,"-I","-B",str(ROOT/"scripts/notes/json_writer_authority.py"),str(root)],input=json.dumps(frame)+"\n",text=True,capture_output=True,check=True,timeout=10)
    reply=json.loads(proc.stdout)
    assert reply["ok"] and reply["data"]["attachmentPolicy"]=="strict"
    assert reply["data"]["sourceHash"]==h
    imported=dispatch("attachment_select",h,selected.as_uri())
    assert base64.b64decode(dispatch("attachment_resolve",None,imported["ref"])["base64"])==OTHER
    # Released CLI permits strict retrieval only after explicit activation.
    frame={"id":"2","op":"attachment_resolve","expected":None,"source":ref}
    proc=subprocess.run([sys.executable,"-I","-B",str(ROOT/"scripts/notes/json_writer_authority.py"),str(root)],input=json.dumps(frame)+"\n",text=True,capture_output=True,check=True,timeout=10)
    assert base64.b64decode(json.loads(proc.stdout)["data"]["base64"])==SVG
    print("R1d7 production admission candidate: strict marker enforcement, restart policy and released strict retrieval PASS")

# Exercise the exact released CLI path in disposable storage, never the
# operator notebook.
with tempfile.TemporaryDirectory() as d:
    import shutil,sys
    base=Path(d);root=base/"notebook";root.mkdir()
    scripts=base/"scripts";shutil.copytree(ROOT/"scripts/notes",scripts)
    script=scripts/"json_writer_authority.py"
    source=script.read_text()
    assert source.count("PRODUCTION_ATTACHMENT_RELEASED=True")==1
    def cli(op,expected=None,value=None):
        frame={"id":"42","op":op,"expected":expected,"source":value}
        proc=subprocess.run([sys.executable,"-I","-B",str(script),str(root)],input=json.dumps(frame)+"\n",text=True,capture_output=True,check=True,timeout=10)
        reply=json.loads(proc.stdout)
        assert reply["id"]=="42" and reply["op"]==op
        return reply
    assert cli("attachment_preflight","ABSENT")["error"]=="AUTHORITY_NOT_INITIALIZED"
    assert cli("load")["data"]["attachmentPolicy"]=="legacy"
    selected=base/"image.svg";selected.write_bytes(SVG)
    assert cli("attachment_select","ABSENT",selected.as_uri())["error"]=="ATTACHMENT_NOT_ACTIVATED"
    assert cli("attachment_import","ABSENT",{})["error"]=="INVALID_ATTACHMENT_FRAME"
    assert cli("attachment_preflight","ABSENT")["data"]["attachmentPolicy"]=="legacy"
    receipt=cli("attachment_backup","ABSENT")["data"]
    assert cli("attachment_activate","ABSENT",receipt["backupHash"])["ok"]
    assert cli("load")["data"]["attachmentPolicy"]=="strict"
    ref=cli("attachment_select","ABSENT",selected.as_uri())["data"]["ref"]
    doc=json.loads(json.dumps(fixtures[-1]))
    doc["notes"][0]["body"]="![Diagram]("+ref+")"
    saved=cli("save","ABSENT",json.dumps(doc))
    assert saved["ok"],saved
    assert cli("load")["data"]["sourceHash"]==saved["data"]["sourceHash"]
    assert base64.b64decode(cli("attachment_resolve",None,ref)["data"]["base64"])==SVG
    print("R1d8 released CLI rehearsal: explicit activation, selection, ordinary save, restart and resolve PASS")

# A cancelled activation may resume from a byte-identical existing backup.
# An interrupted or stale backup requires explicit offline preservation.
with tempfile.TemporaryDirectory() as d:
    root=Path(d);h,ref,doc=setup(root)
    def dispatch(op,expected,source=None):
        return gate.production_attachment_dispatch(root,{"op":op,"expected":expected,"source":source})
    receipt=dispatch("attachment_backup",h)
    path=root/gate.ACTIVATION_BACKUP
    initial=path.read_bytes();stat=path.stat()
    assert dispatch("attachment_backup",h)==receipt
    assert path.read_bytes()==initial and path.stat().st_ino==stat.st_ino
    assert path.stat().st_mtime_ns==stat.st_mtime_ns
    path.write_bytes(initial[:len(initial)//2])
    partial=path.read_bytes();partial_hash=gate.digest(partial)
    refuse(lambda:dispatch("attachment_backup",h),"BACKUP_ALREADY_EXISTS")
    refuse(lambda:gate.archive_activation_backup_candidate(root,h,"0"*64),"BACKUP_CHANGED")
    refuse(lambda:gate.archive_activation_backup_candidate(root,"ABSENT",partial_hash),"SOURCE_CHANGED")
    archive=root/(gate.ACTIVATION_BACKUP+"."+partial_hash+".retained")
    archive.write_bytes(b"conflict");archive.chmod(0o600)
    refuse(lambda:gate.archive_activation_backup_candidate(root,h,partial_hash),"BACKUP_ARCHIVE_CONFLICT")
    assert path.read_bytes()==partial
    # Simulate a process exit after the verified archive copy, before unlink.
    archive.write_bytes(partial)
    result=gate.archive_activation_backup_candidate(root,h,partial_hash)
    assert result["archive"]==archive.name
    assert not path.exists() and archive.read_bytes()==partial
    assert (root/gate.OWNER).read_bytes()==gate.JSON_OWNER
    assert gate.resolve_attachment_candidate(root,ref)==SVG
    assert dispatch("attachment_backup",h)==receipt
    assert path.read_bytes()==initial and archive.read_bytes()==partial
    assert dispatch("attachment_activate",h,receipt["backupHash"])["attachmentPolicy"]=="strict"
    refuse(lambda:gate.archive_activation_backup_candidate(root,h,receipt["backupHash"]),"ATTACHMENT_ALREADY_STRICT")
    print("R1d8 backup resumption: exact reuse, stale rejection, retained recovery and restart-safe archive copy PASS")

# Real authority, ordinary RGB screenshot metadata, unchanged custody bytes.
import struct,zlib
def png_chunk(kind,data):
    return struct.pack(">I",len(data))+kind+data+struct.pack(">I",zlib.crc32(kind+data))
header=b"\x89PNG\r\n\x1a\n"+png_chunk(b"IHDR",struct.pack(">IIBBBBB",2,1,8,2,0,0,0))
metadata=png_chunk(b"sRGB",b"\0")+png_chunk(b"gAMA",struct.pack(">I",45455))+png_chunk(b"pHYs",struct.pack(">IIB",3780,3780,1))
pixels=png_chunk(b"IDAT",zlib.compress(b"\0\xff\0\0\0\xff\0"))
end=png_chunk(b"IEND",b"")
image=header+metadata+pixels+end
with tempfile.TemporaryDirectory() as d:
    root=Path(d);h,ref,doc=setup(root)
    receipt=gate.prepare_attachment_backup_candidate(root,h)
    gate.activate_from_backup_candidate(root,h,receipt["backupHash"])
    selected=root/"screenshot.png";selected.write_bytes(image)
    def select():
        return gate.production_attachment_dispatch(root,{"op":"attachment_select","expected":h,"source":selected.as_uri()})
    imported=select()
    assert gate.resolve_attachment_candidate(root,imported["ref"])==image
    for invalid in (header+metadata+metadata+pixels+end,
                    header+png_chunk(b"sRGB",b"\xff")+pixels+end,
                    header+png_chunk(b"iCCP",b"profile\0\0bad")+pixels+end,
                    header+png_chunk(b"acTL",b"\0"*8)+pixels+end,
                    header+pixels+metadata+end):
        selected.write_bytes(invalid)
        refuse(select,"MEDIA_REJECTED")
    assert gate.resolve_attachment_candidate(root,imported["ref"])==image
    assert gate.load(root)["sourceHash"]==h
    print("R2a production media: standard PNG metadata admitted; malformed, compressed profile and animation rejected; original bytes preserved PASS")

# R2b: high-entropy 1920x1080-ish screenshot dimensions, bounded encoded
# bytes, exact durable retrieval and hard pixel/file limits.
import random
def make_rgb_png(w,h,pixels):
    return (b"\x89PNG\r\n\x1a\n"+
            png_chunk(b"IHDR",struct.pack(">IIBBBBB",w,h,8,2,0,0,0))+
            png_chunk(b"IDAT",zlib.compress(pixels))+png_chunk(b"IEND",b""))
with tempfile.TemporaryDirectory() as d:
    root=Path(d);h,ref,doc=setup(root)
    receipt=gate.prepare_attachment_backup_candidate(root,h)
    gate.activate_from_backup_candidate(root,h,receipt["backupHash"])
    # 1920x1080 with noise in the first 250 rows and solid remainder.
    rng=random.Random(17)
    raw=b"".join(b"\0"+(rng.randbytes(1920*3) if row<250 else bytes(1920*3)) for row in range(1080))
    image=make_rgb_png(1920,1080,raw)
    assert 262144<len(image)<=2097152
    selected=root/"desktop.png";selected.write_bytes(image)
    imported=gate.production_attachment_dispatch(root,{"op":"attachment_select","expected":h,"source":selected.as_uri()})
    response=gate.production_attachment_dispatch(root,{"op":"attachment_resolve","expected":None,"source":imported["ref"]})
    assert response["bytes"]==len(image)
    assert base64.b64decode(response["base64"])==image
    doc["notes"][0]["body"]="![Screenshot]("+imported["ref"]+")"
    saved=gate.save(root,h,json.dumps(doc))
    assert gate.load(root,include_policy=True)["sourceHash"]==saved["sourceHash"]
    for invalid in (make_rgb_png(4097,1,b"\0"),make_rgb_png(4096,4096,b"\0"),image+b"x"*(2097153-len(image))):
        try: gate.attachment_media.validate("png",invalid)
        except gate.attachment_media.MediaRejected: pass
        else: raise AssertionError("image limit bypass")
    print("R2b larger image custody: 1920x1080, over 256 KiB, exact resolve and save; dimension/pixel/byte caps PASS")
