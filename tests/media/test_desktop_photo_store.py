"""Real same desktop owner, photo metadata only, exact lazy restore and resume."""
import os,json,sys,tempfile,hashlib
from pathlib import Path
from PIL import Image
sys.path.insert(0,str(Path(__file__).resolve().parents[2]/"scripts/media"))
from desktop_media_store import DesktopMedia,invoke
from credenza_media_source import fingerprint
with tempfile.TemporaryDirectory() as tmp:
    root=Path(tmp);files=root/"photos";files.mkdir();state=root/"private"/"desktop.json"
    p=files/"Warm.png";Image.new("RGB",(2400,1600),"orange").save(p)
    digest=hashlib.sha256(p.read_bytes()).hexdigest()
    r={"kind":"photo","uri":p.as_uri(),"path":str(p),"folder":str(files),"name":p.name,"identity":fingerprint(p.stat()),"angle":23.0}
    pose={"output":"DP-1","screenWidth":1920,"screenHeight":1080,"x":70,"y":90}
    display={k:pose[k] for k in ("output","screenWidth","screenHeight")}
    def rejected(fn):
        try:fn()
        except (ValueError,OSError):return
        raise AssertionError("unsafe operation admitted")
    store=DesktopMedia(state,root/"takes")
    ident=store.save(r,pose,252)
    assert hashlib.sha256(p.read_bytes()).hexdigest()==digest
    raw=state.read_text();data=json.loads(raw);assert len(raw)<2048 and "iVBOR" not in raw and '"photo"' in raw
    rejected(lambda:store.save(dict(r,angle=120),pose,252))
    rejected(lambda:store.save(dict(r,path=str(files/"unrelated.png")),pose,252))
    cold=DesktopMedia(state,root/"takes")
    rows=cold.restore([display]);assert rows==[{"id":ident,"state":"ready","receipt":r,"pose":pose,"size":252}]
    unavailable=cold.restore([]);assert unavailable==[{"id":ident,"state":"display-unavailable","receipt":r}]
    q=invoke(cold,{"action":"photo-preview","id":ident,"receipt":r,"pose":pose,"size":252})
    assert q["state"]=="photo-ready" and q["media"]["identity"]==r["identity"] and q["media"]["photo"]["sourceWidth"]==2400
    assert state.read_text()==raw
    pose2=dict(pose,x=115,y=120);assert cold.save(r,pose2,252,ident)==ident
    rejected(lambda:cold.photo(ident,r,pose,252))
    assert cold.restore([display])[0]["pose"]==pose2
    assert invoke(cold,{"action":"forget","id":ident,"receipt":r,"pose":pose2,"size":252})["state"]=="forgotten"
    assert cold.restore([display])==[] and hashlib.sha256(p.read_bytes()).hexdigest()==digest
    ident=cold.save(r,pose,252);p.rename(files/"Old.png");Image.new("RGB",(5,5),"blue").save(p)
    assert cold.restore([display])[0]["state"]=="source-unavailable"
    rejected(lambda:cold.photo(ident,r,pose,252))
    rejected(lambda:invoke(cold,{"action":"forget","id":ident,"receipt":r,"pose":pose,"size":252}))
print("DESKTOP_PHOTO_STORE_PASS exact cold pose, identity, lazy thumbnail, move, forget, duplicate/stale refusal, source unchanged")
