"""Ordinary exact horizontal/vertical two-tile layout, real durable journal."""
import json,os,re,sys,tempfile,uuid,copy
from pathlib import Path
from types import SimpleNamespace
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"services/time"))
from MachineCaptureSaveV2 import _legacy_from_geometry
from MachineGeometryV2 import project_geometry
from MachineGeometryStoreV2 import save_pair
from MachineMoveJournal import MoveJournal,suggested_path
from MachineMoveReviewRead import review_interruptions
from MachineOrdinaryTiledGeometry import restore_two_tiles
from MachineRestoreCheckpoint import restore_checkpoint

def rect(x,y,w,h):return dict(x=x,y=y,width=w,height=h)
def leaf(i,app,box):
    return dict(type="con",id=i,app_id=app,rect=box,layout="none",floating="auto_off",percent=None,
                fullscreen_mode=0,nodes=[],floating_nodes=[])
def frame(vertical=False,reverse=False,disturbed=False,extra=False,duplicate=False,nested=False):
    output=dict(name="DP-3",active=True,rect=rect(0,0,1000,700),scale=1,transform="normal")
    workspaces=[dict(name="12",output="DP-3")]
    apps=[("alpha",101),("beta",102)]
    if reverse:apps.reverse()
    split=(300 if disturbed else 260) if vertical else (600 if disturbed else 400)
    if vertical:boxes=[rect(0,0,1000,split),rect(0,split+10,1000,690-split)]
    else:boxes=[rect(0,0,split,700),rect(split+10,0,990-split,700)]
    nodes=[leaf(i,app,box) for (app,i),box in zip(apps,boxes)]
    if extra or duplicate:nodes.append(leaf(103,"alpha" if duplicate else "unrelated",rect(0,0,100,100)))
    layout="splitv" if vertical else "splith"
    if nested:nodes=[dict(type="con",id=999,rect=output["rect"],layout="tabbed",percent=1,
                         nodes=nodes,floating_nodes=[])]
    tree=dict(type="root",nodes=[dict(type="output",name="DP-3",nodes=[dict(type="workspace",name="12",
        rect=output["rect"],layout=layout,nodes=nodes,floating_nodes=[])])])
    return [output],workspaces,tree
class Fake:
    def __init__(self,**kw):
        self.state=frame(**kw);self.commands=[];self.no_effect=False;self.tag="c"*64;self.change_session=False
    def ws(self):return self.state[2]["nodes"][0]["nodes"][0]
    def read(self,argv,**kw):
        assert argv[:3]==["swaymsg","-r","-t"] and kw["shell"] is False
        return SimpleNamespace(stdout=json.dumps(self.state[{"get_outputs":0,"get_workspaces":1,"get_tree":2}[argv[3]]]).encode(),returncode=0)
    def command(self,argv,**kw):
        assert argv[:4]==["swaymsg","-r","-t","command"] and kw["shell"] is False
        assert MoveJournal(suggested_path()).pending()[0]["phase"]=="dispatching"
        cmd=argv[4];self.commands.append(cmd)
        nodes=self.ws()["nodes"]
        if not self.no_effect:
            if m:=re.fullmatch(r"\[con_id=(\d+)\] swap container with con_id (\d+)",cmd):
                assert {int(m[1]),int(m[2])}=={n["id"] for n in nodes}
                nodes[0]["rect"],nodes[1]["rect"]=nodes[1]["rect"],nodes[0]["rect"];nodes.reverse()
            elif m:=re.fullmatch(r"\[con_id=(\d+)\] resize set (width|height) (\d+) px",cmd):
                first,second=nodes;assert first["id"]==int(m[1]);size=int(m[3])
                if m[2]=="width":first["rect"]=rect(0,0,size,700);second["rect"]=rect(size+10,0,990-size,700)
                else:first["rect"]=rect(0,0,1000,size);second["rect"]=rect(0,size+10,1000,690-size)
            else:raise AssertionError(cmd)
        if self.change_session:self.tag="d"*64
        return SimpleNamespace(stdout=b'[{"success":true}]',returncode=0)
    def probe(self):return self.tag

def save(tmp,vertical=False):
    os.environ["XDG_DATA_HOME"]=str(tmp)
    geo=project_geometry(*frame(vertical=vertical),window_keys={101:str(uuid.uuid4()),102:str(uuid.uuid4())})
    old=_legacy_from_geometry(geo,label="synthetic two tiles",captured_at="2026-12-01T00:00:00+00:00")
    return save_pair(old,geo)["checkpoint"]["id"],old,geo

def run(f,cid,doc,geo):
    return restore_two_tiles(cid,doc,geo,"12",read_runner=f.read,command_runner=f.command,probe=f.probe,sleep=lambda _:None)
for vertical in (False,True):
    with tempfile.TemporaryDirectory() as tmp:
        cid,doc,geo=save(tmp,vertical)
        f=Fake(vertical=vertical,reverse=True,disturbed=True)
        result=run(f,cid,doc,geo);assert result["status"]=="verified",result
        assert f.commands==["[con_id=101] swap container with con_id 102",
                           "[con_id=101] resize set "+("height 260" if vertical else "width 400")+" px"], f.commands
        assert run(f,cid,doc,geo)["status"]=="already" and len(f.commands)==2
        assert not MoveJournal(suggested_path()).pending()
        for opts in ({"extra":True},{"duplicate":True},{"nested":True},{"vertical":not vertical}):
            kw={"vertical":vertical};kw.update(opts);f=Fake(**kw)
            assert run(f,cid,doc,geo)["status"]=="unavailable" and not f.commands
        f=Fake(vertical=vertical);f.state[0][0]["scale"]=1.25
        assert run(f,cid,doc,geo)["status"]=="unavailable" and not f.commands
        f=Fake(vertical=vertical,disturbed=True)
        result=restore_checkpoint(cid,read_runner=f.read,command_runner=f.command,
            tiled_adapter=lambda *args,**kwargs:restore_two_tiles(*args,**kwargs,probe=f.probe),
            sleep=lambda _:None)
        assert result["status"]=="complete" and result["tiled_geometry_counts"]["verified"]==2,result
        assert result["counts"]["moved"]==2 and not result["counts"]["in_place"]
    with tempfile.TemporaryDirectory() as tmp:
        cid,doc,geo=save(tmp,vertical)
        f=Fake(vertical=vertical,reverse=True,disturbed=True);f.no_effect=True
        result=run(f,cid,doc,geo);assert result["status"]=="uncertain" and len(f.commands)==1,result
        pending=MoveJournal(suggested_path()).pending();assert len(pending)==1 and len(pending[0]["before"]["placements"])==2
        review=review_interruptions(journal=MoveJournal(suggested_path()),read_runner=f.read)
        assert review["items"][0]["advisory_state"]=="two_tile_geometry_requires_manual_review"
        assert len(review["items"][0]["target_rect"])==2
        assert restore_checkpoint(cid,read_runner=f.read,command_runner=f.command)["status"]=="needs_attention"
        assert len(f.commands)==1
print("ORDINARY_TWO_TILES_PASS horizontal, vertical, reversed order, actual both rectangles, unchanged full membership, no uncertainty replay")
