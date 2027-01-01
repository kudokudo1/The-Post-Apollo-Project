"""Real cold archive/save/open with bounded content-addressed proof ICC."""
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
from urllib.parse import urlsplit,unquote

ROOT=Path(__file__).resolve().parents[2]
SCRIPT=ROOT/"scripts/soul/canvas_archive.py"
paths=[Path(os.environ.get("PA_TEST_CMYK_ICC","/usr/share/color/icc/ghostscript/default_cmyk.icc")),Path("/usr/share/ghostscript/iccprofiles/default_cmyk.icc")]
raw=next(p for p in paths if p.is_file()).read_bytes()
digest=hashlib.sha256(raw).hexdigest()
with tempfile.TemporaryDirectory() as temp:
    p=Path(temp)/"selected #.icc";p.write_bytes(raw)
    env=dict(os.environ,XDG_DATA_HOME=str(Path(temp)/"data"))
    def call(req):
        proc=subprocess.run([sys.executable,"-B",str(SCRIPT)],input=json.dumps(req)+"\n",text=True,capture_output=True,env=env,check=True)
        return json.loads(proc.stdout)
    stage=call({"operation":"stage-color-proof","uri":p.as_uri(),"intent":"relative","digest":digest})
    assert stage["ok"],stage
    ref=stage["profile"]
    actual=Path(unquote(urlsplit(stage["source"]).path))
    assert actual.read_bytes()==raw and actual.name==digest+".icc" and actual.parent.name=="profiles"
    # New and legacy document versions may persist the view settings without
    # migrating size or any working RGB, Paper or artwork fields.
    mark={"kind":"stroke","tool":"pencil","color":"#00ff00","width":3,"opacity":100,"points":[[10,10],[20,20]]}
    layer={"id":"layer-1","name":"Paint","visible":True,"opacity":100,"content":[mark]}
    board={"version":1,"name":"Color profile","x":20,"y":30,"size":120,"worldWidth":960,"worldHeight":720,"camera":{"x":0,"y":0,"zoom":1},"content":[],"layers":[layer],"selectedLayerId":"layer-1","nextLayerId":2,"proofProfile":ref}
    saved=call({"operation":"save","source":None,"document":board})["entry"]
    p.write_bytes(b"changed")
    assert not call({"operation":"stage-color-proof","uri":p.as_uri(),"intent":"relative","digest":digest})["ok"]
    opened=call({"operation":"open","ref":saved["ref"]})
    assert opened["entry"]["document"]==board and opened["assetSources"][digest]==actual.as_uri()
    # Tampered optional proof cannot conceal or destroy original artwork.
    actual.write_bytes(b"corrupt fixture")
    reopened=call({"operation":"open","ref":saved["ref"]})
    assert reopened["ok"] and reopened["entry"]["document"]==board and digest not in reopened["assetSources"]
    assert not call({"operation":"save","source":saved["ref"],"document":board})["ok"]
    clean=dict(board);del clean["proofProfile"]
    saved_clean=call({"operation":"save","source":saved["ref"],"document":clean})["entry"]
    assert call({"operation":"open","ref":saved_clean["ref"]})["entry"]["document"]==clean
    assert not call({"operation":"save","source":None,"document":dict(board,proofProfile=dict(ref,uri=p.as_uri()))})["ok"]
print("SOUL_ICC_STORE_PASS: exact local ICC custody, cold reopen, stale input refusal, corrupt proof does not hide artwork")
