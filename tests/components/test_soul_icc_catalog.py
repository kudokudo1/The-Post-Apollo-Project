"""Real offline ICC catalog and canonical RGB/CMYK archive admission."""
import hashlib
import os
from pathlib import Path
import sys
import tempfile
from PIL import ImageCms
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"scripts/soul"))
import color_profile_catalog as Catalog
import canvas_archive as Archive
import color_profile_store as Icc

rows=Catalog.list_profiles()
assert len(rows)==len(Catalog.ENTRIES)
rgb=next(r for r in rows if r["space"]=="RGB" and r["available"])
cmyk=next(r for r in rows if r["space"]=="CMYK" and r["available"])
def receipt(row):return {k:row[k] for k in ("id","digest")}
def refused(fn):
    try:fn()
    except (ValueError,OSError):return
    raise AssertionError("wrong ICC accepted")
assert all(not r["available"] for r in Catalog.list_profiles(lambda uri:b"invalid"))
# No profile may be selected by arbitrary path, incorrect digest or wrong color model.
refused(lambda:Catalog.resolve({"id":"/tmp/anything.icc","digest":"0"*64},"RGB"))
refused(lambda:Catalog.resolve(dict(receipt(rgb),digest="0"*64),"RGB"))
refused(lambda:Catalog.resolve(receipt(cmyk),"RGB"))
refused(lambda:Catalog.resolve(receipt(rgb),"CMYK"))
refused(lambda:Catalog.resolve(receipt(rgb),"RGB",lambda uri:b"invalid"))
raw=Catalog.resolve(receipt(rgb),"RGB")
assert hashlib.sha256(raw).hexdigest()==rgb["digest"]
with tempfile.TemporaryDirectory() as tmp:
    os.environ["XDG_DATA_HOME"]=tmp
    refused(lambda:Archive.run({"operation":"stage-working-profile","catalogProfile":dict(receipt(rgb),digest="0"*64)}))
    assert not Path(tmp,"post-apollo").exists()
    staged=Archive.run({"operation":"stage-working-profile","catalogProfile":receipt(rgb)})
    assert staged["profile"]==Icc.working_receipt(raw)
    assert Icc.verify_working(Archive.asset_folder(Archive.folder(False),False),staged["profile"])[0]==raw
    # Existing explicit local file route is still supported and yields the same exact asset.
    custom=Path(tmp)/"custom.icc";custom.write_bytes(raw)
    assert Archive.run({"operation":"stage-working-profile","uri":custom.as_uri()})==staged
    print_raw=Catalog.resolve(receipt(cmyk),"CMYK")
    req={"operation":"create-print-cmyk","width":16,"height":16,"dpi":96,"ink":[0,0,0,0],"transparent":False,"tiled":False,"catalogProfile":receipt(cmyk)}
    rejected=dict(req,catalogProfile=receipt(rgb));refused(lambda:Archive.run(rejected))
    rejected=dict(req,profileUri=custom.as_uri());refused(lambda:Archive.run(rejected))
    result=Archive.run(req)
    assert result["ok"] and result["image"]["cmyk"]["profileSha256"]==hashlib.sha256(print_raw).hexdigest()
    assert staged["profile"]["space"]=="RGB" and cmyk["space"]=="CMYK"
print("SOUL_ICC_CATALOG_PASS actual exact installed RGB and CMYK, missing/invalid/changed refused, custom retained")
