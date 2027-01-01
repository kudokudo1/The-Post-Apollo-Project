"""Ordinary complete matched tiled split tree: exact synthetic commands + real journal."""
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
from MachineOrdinarySplitGeometry import restore_split_tree,_boundaries
from MachineRestoreCheckpoint import restore_checkpoint

def rect(x,y,w,h):return dict(x=x,y=y,width=w,height=h)
def leaf(i,app,box):
    return dict(type="con",id=i,app_id=app,rect=box,layout="none",floating="auto_off",percent=None,
                fullscreen_mode=0,nodes=[],floating_nodes=[])
def split(i,layout,box,children):
    return dict(type="con",id=i,rect=box,layout=layout,percent=None,nodes=children,floating_nodes=[])
def frame(nested=False,disturbed=False,extra=False,mismatch=False):
    output=dict(name="DP-3",active=True,rect=rect(0,0,1000,700),scale=1,transform="normal")
    if not nested:
        widths=[100,100,790] if disturbed else [300,300,390]
        order=[("gamma",103),("alpha",101),("beta",102)] if disturbed else [("alpha",101),("beta",102),("gamma",103)]
        pos=0;nodes=[]
        for (app,i),w in zip(order,widths):
            nodes.append(leaf(i,app,rect(pos,0,w,700)));pos+=w+5
    else:
        if disturbed:
            nodes=[leaf(103,"gamma",rect(0,0,650,700)),
                   split(200,"splitv",rect(655,0,345,700),[leaf(102,"beta",rect(655,0,345,450)),leaf(101,"alpha",rect(655,455,345,245))])]
        else:
            nodes=[split(200,"splitv",rect(0,0,350,700),[leaf(101,"alpha",rect(0,0,350,280)),leaf(102,"beta",rect(0,285,350,415))]),
                   leaf(103,"gamma",rect(355,0,645,700))]
        if mismatch:nodes[0 if not disturbed else 1]["layout"]="splith"
    if extra:nodes.append(leaf(104,"extra",rect(0,0,100,100)))
    tree=dict(type="root",nodes=[dict(type="output",name="DP-3",nodes=[dict(type="workspace",name="12",rect=output["rect"],layout="splith",nodes=nodes,floating_nodes=[])])])
    return [output],[dict(name="12",output="DP-3")],tree
class Fake:
    def __init__(self,**kw):
        self.state=frame(**kw);self.commands=[];self.no_effect=False;self.tag="e"*64;self.change_session=False
    def ws(self):return self.state[2]["nodes"][0]["nodes"][0]
    def find(self,cid,node=None):
        node=node or self.ws()
        for i,c in enumerate(node["nodes"]):
            if c["id"]==cid:return node,i,c
            if c["nodes"]:
                got=self.find(cid,c)
                if got:return got
        return None
    def read(self,argv,**kw):
        assert kw["shell"] is False
        return SimpleNamespace(stdout=json.dumps(self.state[{"get_outputs":0,"get_workspaces":1,"get_tree":2}[argv[3]]]).encode(),returncode=0)
    def reflow(self,node,target):
        # Sway-like relative child split reflow only for affected subtree.
        old=node["rect"];node["rect"]=target
        if not node["nodes"]:return
        size,coord=("width","x") if node["layout"]=="splith" else ("height","y")
        osize,ocoord=("height","y") if size=="width" else ("width","x")
        old_avail=old[size]-5*(len(node["nodes"])-1);new_avail=target[size]-5*(len(node["nodes"])-1)
        pos=target[coord];used=0
        for i,c in enumerate(node["nodes"]):
            amount=new_avail-used if i==len(node["nodes"])-1 else round(c["rect"][size]*new_avail/old_avail)
            r={size:amount,coord:pos,osize:target[osize],ocoord:target[ocoord]}
            self.reflow(c,r);pos+=amount+5;used+=amount
    def command(self,argv,**kw):
        assert argv[:4]==["swaymsg","-r","-t","command"] and kw["shell"] is False
        assert MoveJournal(suggested_path()).pending()[0]["phase"]=="dispatching"
        cmd=argv[4];self.commands.append(cmd)
        if not self.no_effect:
            if m:=re.fullmatch(r"\[con_id=(\d+)\] swap container with con_id (\d+)",cmd):
                p,i,a=self.find(int(m[1]));q,j,b=self.find(int(m[2]));assert p is q
                ar,br=a["rect"],b["rect"];self.reflow(a,br);self.reflow(b,ar);p["nodes"][i],p["nodes"][j]=b,a
            elif m:=re.fullmatch(r"\[con_id=(\d+)\] resize (grow|shrink) (right|down) (\d+) px",cmd):
                p,i,a=self.find(int(m[1]));b=p["nodes"][i+1]
                size,coord=("width","x") if m[3]=="right" else ("height","y")
                assert (p["layout"]=="splith")== (m[3]=="right")
                d=int(m[4])*(1 if m[2]=="grow" else -1)
                self.reflow(a,{**a["rect"],size:a["rect"][size]+d})
                self.reflow(b,{**b["rect"],size:b["rect"][size]-d,coord:b["rect"][coord]+d})
            else:raise AssertionError(cmd)
        if self.change_session:self.tag="f"*64
        return SimpleNamespace(stdout=b'[{"success":true}]',returncode=0)
    def probe(self):return self.tag

def save(tmp,nested=False):
    os.environ["XDG_DATA_HOME"]=str(tmp)
    geo=project_geometry(*frame(nested=nested),window_keys={i:str(uuid.uuid4()) for i in (101,102,103)})
    doc=_legacy_from_geometry(geo,label="synthetic full split tree",captured_at="2026-12-01T00:00:00+00:00")
    return save_pair(doc,geo)["checkpoint"]["id"],doc,geo
def call(f,cid,doc,geo):
    return restore_split_tree(cid,doc,geo,"12",read_runner=f.read,command_runner=f.command,probe=f.probe,sleep=lambda _:None)
def live_rects(f):return {app:f.find(i)[2]["rect"] for app,i in (("alpha",101),("beta",102),("gamma",103))}
for nested in (False,True):
    with tempfile.TemporaryDirectory() as tmp:
        cid,doc,geo=save(tmp,nested)
        f=Fake(nested=nested,disturbed=True);result=call(f,cid,doc,geo)
        assert result["status"]=="verified",result
        assert live_rects(f)=={w["app_id"]:w["rect"] for w in geo["windows"]}
        if not nested:
            assert f.commands[-2:]==["[con_id=102] resize grow right 400 px","[con_id=101] resize grow right 200 px"],f.commands
        else:
            assert any("[con_id=200]" in c and "resize" in c for c in f.commands),f.commands
        assert not MoveJournal(suggested_path()).pending()
        count=len(f.commands);assert call(f,cid,doc,geo)["status"]=="already" and len(f.commands)==count
        f=Fake(nested=nested,extra=True);assert call(f,cid,doc,geo)["status"]=="unavailable" and not f.commands
        f=Fake(nested=not nested)
        if not nested:
            assert call(f,cid,doc,geo)["status"]=="unavailable" and not f.commands
        else:
            # Flat cold launch is newly admitted. A failed first command
            # must retain a complete journal and stop, never assume success.
            f.no_effect=True
            assert call(f,cid,doc,geo)["status"]=="uncertain" and len(f.commands)==1
            assert MoveJournal(suggested_path()).pending()
            # Keep the following independent regression in a fresh journal.
            os.environ["XDG_DATA_HOME"]=str(Path(tmp)/"independent")
            cid,doc,geo=save(os.environ["XDG_DATA_HOME"],nested)
        f=Fake(nested=nested,disturbed=True)
        result=restore_checkpoint(cid,read_runner=f.read,command_runner=f.command,
             split_adapter=lambda *args,**kwargs:restore_split_tree(*args,**kwargs,probe=f.probe),sleep=lambda _:None)
        assert result["status"]=="complete" and result["tiled_geometry_counts"]["verified"]==3,result
    with tempfile.TemporaryDirectory() as tmp:
        cid,doc,geo=save(tmp,nested);f=Fake(nested=nested,disturbed=True);f.no_effect=True
        assert call(f,cid,doc,geo)["status"]=="uncertain" and len(f.commands)==1
        pending=MoveJournal(suggested_path()).pending()[0]
        assert len(pending["before"]["placements"])==3 and pending["before"]["groups"]==([] if not nested else [{"con_id":200,"depth":1,"apps":["alpha","beta"]}])
        review=review_interruptions(journal=MoveJournal(suggested_path()),read_runner=f.read)
        assert review["items"][0]["advisory_state"]=="split_tree_geometry_requires_manual_review"
        assert restore_checkpoint(cid,read_runner=f.read,command_runner=f.command)["status"]=="needs_attention" and len(f.commands)==1
print("ORDINARY_SPLIT_TREE_PASS exact flat three and nested three, safe directional donor order, internal group IDs, unrelated refusal and no replay")
