"""Real LittleCMS RGB/CMYK proof, exact receipt, malformed and changed profiles."""
import base64
import hashlib
import io
import json
import os
from pathlib import Path
import shutil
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
