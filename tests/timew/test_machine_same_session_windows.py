#!/usr/bin/env python3
"""Exact saved duplicate floating identity, real SQLite and synthetic Sway frames."""
import copy,json,os,re,sys,tempfile
from pathlib import Path
from types import SimpleNamespace
sys.path.insert(0,str(Path(__file__).resolve().parents[2]/"services/time"))
from MachineCaptureSaveV2 import capture_and_save
from MachineRestoreCheckpoint import restore_checkpoint
from MachineSameSessionWindowIdentity import FIELD,load_receipt
from MachineGeometryStoreV2 import load_geometry
from MachineMoveJournal import MoveJournal,suggested_path

def rect(x,y,w,h):return dict(x=x,y=y,width=w,height=h)
def leaf(cid,life,x):
    return dict(id=cid,type="con",app_id="same-browser",name="PRIVATE FIXTURE TITLE",rect=rect(x,100,350,250),
                floating="user_on",layout="none",fullscreen_mode=0,nodes=[],floating_nodes=[],**{FIELD:life})
class Fake:
    def __init__(self):
        self.windows=[leaf(11,101,40),leaf(12,102,550)];self.session="a"*64;self.commands=[]
    def probe(self):return self.session
    def read(self,argv,**kwargs):
        out=dict(name="DP-1",active=True,rect=rect(0,0,1200,800),scale=1,transform="normal")
        ws=dict(type="workspace",name="1",output="DP-1",rect=out["rect"],layout="splith",nodes=[],floating_nodes=self.windows)
        tree=dict(type="root",nodes=[dict(type="output",name="DP-1",nodes=[ws],floating_nodes=[])])
        return SimpleNamespace(stdout=json.dumps({"get_outputs":[out],"get_workspaces":[ws],"get_tree":tree}[argv[3]]).encode(),returncode=0)
    def command(self,argv,**kwargs):
        m=re.fullmatch(r"\[con_id=(\d+)\] (.*)",argv[4]); assert m
        self.commands.append(int(m[1]));w=next(w for w in self.windows if w["id"]==int(m[1]))
        assert MoveJournal(suggested_path()).pending()[0]["phase"]=="dispatching"
        if r:=re.fullmatch(r"resize set (\d+) px (\d+) px",m[2]):
            w["rect"].update(width=int(r[1]),height=int(r[2]))
        elif r:=re.fullmatch(r"move absolute position (-?\d+) px (-?\d+) px",m[2]):
            w["rect"].update(x=int(r[1]),y=int(r[2]))
        else:raise AssertionError(m[2])
        return SimpleNamespace(stdout=b'[{"success":true}]',returncode=0)
    def save(self,**kw):return capture_and_save(read_runner=self.read,identity_probe=self.probe,**kw)["checkpoint"]["id"]
    def restore(self,cid):return restore_checkpoint(cid,read_runner=self.read,command_runner=self.command,identity_probe=self.probe,
            launch_runner=lambda *a,**k: (_ for _ in ()).throw(AssertionError("never launch duplicate")),sleep=lambda _:None)
    def disrupt(self):
        self.windows[0]["rect"]=rect(150,200,270,200);self.windows[1]["rect"]=rect(800,300,250,200)

with tempfile.TemporaryDirectory() as d:
    os.environ["XDG_DATA_HOME"]=d
    f=Fake();cid=f.save();target=copy.deepcopy(f.windows)
    geo=load_geometry(cid)["geometry"];receipt=load_receipt(cid,geo)
    assert len(receipt["rows"])==2 and "PRIVATE FIXTURE" not in json.dumps(receipt)
    f.disrupt();f.windows.append(leaf(13,103,100));extra=copy.deepcopy(f.windows[-1])
    result=f.restore(cid);assert result["geometry_counts"]["verified"]==2,result
    assert f.windows[:2]==target and f.windows[-1]==extra and set(f.commands)=={11,12}
    f.commands.clear();f.disrupt();f.session="b"*64
    assert f.restore(cid)["geometry_counts"]["unavailable"]==2 and not f.commands
    f.session="a"*64;f.windows[1][FIELD]=999
    assert f.restore(cid)["geometry_counts"]["unavailable"]==2 and not f.commands
    f.windows[1][FIELD]=102;f.windows.pop(1)
    assert f.restore(cid)["geometry_counts"]["unavailable"]==2 and not f.commands
with tempfile.TemporaryDirectory() as d:
    os.environ["XDG_DATA_HOME"]=d
    f=Fake()
    for w in f.windows:w.pop(FIELD)
    cid=f.save()
    assert load_receipt(cid,load_geometry(cid)["geometry"]) is None
    f.disrupt();assert f.restore(cid)["geometry_counts"]["unavailable"]==2 and not f.commands
print("SAME_SESSION_DUPLICATES_PASS actual SAVE and RESTORE, extra untouched, lost lifetime/session and old compositor refused")
