"""Real LittleCMS RGB/CMYK proof, exact receipt, malformed and changed profiles."""
import base64
import hashlib
import io
import json
import os
from pathlib import Path
import struct
import subprocess
import sys
import tempfile
from PIL import Image, ImageCms

ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"scripts/soul"))
import color_profile_proof as Proof

paths=[Path(os.environ.get("PA_TEST_CMYK_ICC","/usr/share/color/icc/ghostscript/default_cmyk.icc")),Path("/usr/share/ghostscript/iccprofiles/default_cmyk.icc")]
profile=next(p for p in paths if p.is_file())
raw=profile.read_bytes()
direct=[]
for intent in Proof.INTENTS:
    t,_,space=Proof.transform(raw,intent)
    assert space=="CMYK"
    result=Proof.atlas(raw,intent)
    assert result["digest"]==hashlib.sha256(raw).hexdigest()
    with Image.open(io.BytesIO(base64.b64decode(result["lut"].split(",",1)[1]))) as atlas:
        assert atlas.size==(585,520)
        green=ImageCms.applyTransform(Image.new("RGB",(1,1),(0,255,0)),t).getpixel((0,0))
        assert atlas.getpixel((0,64))==green
        direct.append(green)
assert len(set(direct))>=2
# A stock SWOP profile may alias all three output intent tables. Create a
# synthetic test-only copy with distinct B2A0/B2A2 output curves, leaving
# device-to-PCS A2B tables unchanged. This independently detects swapping
# LCMS's output-intent and display-intent arguments.
def distinct_intents(raw):
    data=bytearray(raw)
    tags={bytes(data[i:i+4]):i for i in range(132,132+12*int.from_bytes(data[128:132],"big"),12)}
    for name, factor in ((b"B2A0",.65),(b"B2A2",.25)):
        idx=tags[name];off,sz=struct.unpack(">II",data[idx+4:idx+12])
        table=bytearray(data[off:off+sz])
        # The CI Ghostscript SWOP profile uses an ICC LUT8 output table.
        assert table[:4]==b"mft1" and table[9]==4
        start=48+256*table[8]+table[10]**table[8]*table[9]
        assert start+256*table[9]==len(table)
        table[start+256:start+512]=bytes(round(i*factor) for i in table[start+256:start+512])
        while len(data)%4:data.append(0)
        pos=len(data);data.extend(table);data[idx+4:idx+12]=struct.pack(">II",pos,sz)
    data[:4]=struct.pack(">I",len(data));data[84:100]=bytes(16)
    return bytes(data)

test_raw=distinct_intents(raw)
prof=Proof.checked_profile(test_raw)
srgb_display=ImageCms.createProfile("sRGB")
rgb=Image.new("RGB",(1,1),(255,0,0))
witnesses=[]
for name,intent in Proof.INTENTS.items():
    to_device=ImageCms.buildTransform(srgb_display,prof,"RGB","CMYK",renderingIntent=intent)
    from_device=ImageCms.buildTransform(prof,srgb_display,"CMYK","RGB",renderingIntent=3 if name=="absolute" else 1)
    separation=ImageCms.applyTransform(rgb,to_device)
    reference=ImageCms.applyTransform(separation,from_device).getpixel((0,0))
    actual=ImageCms.applyTransform(rgb,Proof.transform(test_raw,name)[0]).getpixel((0,0))
    assert all(abs(a-b)<=3 for a,b in zip(actual,reference)),(name,actual,reference)
    witnesses.append((separation.getpixel((0,0)),actual))
assert len({p[0] for p in witnesses[:3]})==3,witnesses
assert len({p[1] for p in witnesses})==4,witnesses
print("ICC_INTENT_WITNESSES",witnesses)

srgb=ImageCms.ImageCmsProfile(ImageCms.createProfile("sRGB")).tobytes()
assert Proof.atlas(srgb,"relative")["space"]=="RGB"

with tempfile.TemporaryDirectory() as temp:
    p=Path(temp)/"profile #.icc"
    p.write_bytes(raw)
    def request(uri,**kw):
        return subprocess.run([sys.executable,"-B",str(ROOT/"scripts/soul/color_profile_proof.py")],
                              input=json.dumps({"uri":uri,"intent":"relative",**kw})+"\n",text=True,capture_output=True)
    good=request(p.as_uri())
    assert good.returncode==0,good.stderr
    receipt=json.loads(good.stdout)
    assert receipt["digest"]==hashlib.sha256(raw).hexdigest()
    changed=request(p.as_uri(),expectedDigest="0"*64)
    assert changed.returncode!=0 and json.loads(changed.stdout)["reason"]=="ICC CHANGED // RESELECT PROFILE"
    assert request("https://localhost/example.icc").returncode!=0
    link=Path(temp)/"link.icc";link.symlink_to(p)
    assert request(link.as_uri()).returncode!=0
    p.write_bytes(b"malformed")
    assert request(p.as_uri()).returncode!=0
    out=os.environ.get("PA_SOUL_PROOF_TEST_OUTPUT")
    if out:
        Path(out).write_bytes(base64.b64decode(receipt["lut"].split(",",1)[1]))
        # Exact expected native pixel: computed from installed ICC, not baked
        # values tied to a single distribution's profile package revision.
        Path(out+".json").write_text(json.dumps(direct[1]))
print("SOUL_ICC_PROOF_PASS: real RGB and CMYK, four intents, exact LUT node, verified local URI and stale-profile refusal")
