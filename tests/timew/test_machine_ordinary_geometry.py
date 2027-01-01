#!/usr/bin/env python3
"""Ordinary explicit floating restore: bounded synthetic compositor and real DB."""
import json
import os
from pathlib import Path
import re
import tempfile
from types import SimpleNamespace
import sys
import uuid
import copy

ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"services/time"))
from MachineCaptureSaveV2 import _legacy_from_geometry
from MachineGeometryV2 import project_geometry
from MachineGeometryStoreV2 import save_pair
from MachineOrdinaryGeometry import restore_floating,read_saved
from MachineMoveJournal import MoveJournal,suggested_path
from MachineMoveReviewRead import review_interruptions
from MachineRestoreCheckpoint import restore_checkpoint

def rect(x,y,w,h):return dict(x=x,y=y,width=w,height=h)
def leaf(cid,app,box,floating=True):
    return dict(type="floating_con" if floating else "con",id=cid,app_id=app,rect=box,
                layout="none",floating="user_on" if floating else "auto_off",percent=None,
                fullscreen_mode=0,nodes=[],floating_nodes=[])
def frame(app="unique", cid=11, box=None, translated=0, floating=True, in_other=False, duplicate=False):
    out=[dict(name="DP-3",active=True,rect=rect(0,0,1000,700),scale=1,transform="normal"),
         dict(name="HDMI-A-1",active=True,rect=rect(1000+translated,0,1000,700),scale=1,transform="normal")]
    ws=[dict(name="1",output="DP-3"),dict(name="2",output="HDMI-A-1")]
    a=dict(type="workspace",name="1",layout="splith",rect=out[0]["rect"],nodes=[],floating_nodes=[])
    b=dict(type="workspace",name="2",layout="splith",rect=out[1]["rect"],nodes=[],floating_nodes=[])
    target=a if in_other else b
    target["floating_nodes" if floating else "nodes"].append(leaf(cid,app,box or rect(1100,80,500,360),floating))
    a["floating_nodes"].append(leaf(90,"unrelated",rect(20,20,220,180)))
    if duplicate:a["floating_nodes"].append(leaf(91,app,rect(50,40,220,180)))
    tree=dict(type="root",nodes=[dict(type="output",name="DP-3",nodes=[a]),dict(type="output",name="HDMI-A-1",nodes=[b])])
    return out,ws,tree
class Fake:
    def __init__(self,**opts):
        inactive=opts.pop("inactive_target",False)
        self.state=frame(cid=110,box=rect(50,60,380,250) if opts.get("in_other") else rect(1200,160,380,250),**opts)
        self.commands=[];self.no_effect=False;self.tag="a"*64;self.change_session=False
        self.inactive_target=inactive
        if inactive:
            ws=self.state[2]["nodes"][1]["nodes"][0]
            # Same output, currently visible workspace 3; saved workspace 2
            # is inactive. Absolute positioning picks workspace 3 on Sway.
            active=dict(type="workspace",name="3",layout="splith",rect=ws["rect"],nodes=[],floating_nodes=[])
            self.state[2]["nodes"][1]["nodes"].append(active)
            self.state[1].append(dict(name="3",output="HDMI-A-1"))

    def window(self):
        for output in self.state[2]["nodes"]:
            for ws in output["nodes"]:
                for coll in ("nodes","floating_nodes"):
                    for node in ws[coll]:
                        if node["id"]==110:return ws,coll,node
        raise AssertionError("missing target")
    def read(self,argv,**kw):
        assert argv[:3]==["swaymsg","-r","-t"] and kw["shell"] is False
        return SimpleNamespace(stdout=json.dumps(self.state[{"get_outputs":0,"get_workspaces":1,"get_tree":2}[argv[3]]]).encode(),returncode=0)
    def command(self,argv,**kw):
        assert argv[:4]==["swaymsg","-r","-t","command"] and kw["shell"] is False
        assert argv[4].startswith("[con_id=110] ")
        assert MoveJournal(suggested_path()).pending()[0]["phase"]=="dispatching"
        command=argv[4][len("[con_id=110] "):];self.commands.append(command)
        ws,coll,win=self.window()
        if not self.no_effect:
            if command=="floating enable":
                ws[coll].remove(win);ws["floating_nodes"].append(win);win.update(type="floating_con",floating="user_on")
            elif command=="move container to output HDMI-A-1":
                ws[coll].remove(win);self.state[2]["nodes"][1]["nodes"][0][coll].append(win)
                win["rect"]["x"]+=1000
            elif command=="move --no-auto-back-and-forth container to workspace 2":
                ws[coll].remove(win);self.state[2]["nodes"][1]["nodes"][0][coll].append(win)
            elif found:=re.fullmatch(r"resize set (\d+) px (\d+) px",command):
                win["rect"].update(width=int(found[1]),height=int(found[2]))
                # Real compositor may recenter after resize; subsequent exact
                # absolute-position command must handle that observed change.
                win["rect"]["x"]-=12
            elif found:=re.fullmatch(r"move absolute position (-?\d+) px (-?\d+) px",command):
                win["rect"].update(x=int(found[1]),y=int(found[2]))
                if self.inactive_target and ws["name"]=="2":
                    ws[coll].remove(win);self.state[2]["nodes"][1]["nodes"][1][coll].append(win)
            else:raise AssertionError(command)
        if self.change_session:self.tag="b"*64
        return SimpleNamespace(stdout=b'[{"success":true}]',returncode=0)
    def probe(self):return self.tag

def make_saved(tmp,app="unique"):
    os.environ["XDG_DATA_HOME"]=str(tmp)
    geo=project_geometry(*frame(app=app),window_keys={11:str(uuid.uuid4()),90:str(uuid.uuid4())})
    old=_legacy_from_geometry(geo,label="synthetic geometry",captured_at="2026-12-01T00:00:00+00:00")
    # Pair includes unrelated saved anchor (unique, and separately already).
    cid=save_pair(old,geo)["checkpoint"]["id"]
    assert read_saved(cid,old)==geo
    return cid,old,geo

def call(fake,cid,old,geo,**kw):
    return restore_floating(cid,old,geo,"unique",read_runner=fake.read,
           command_runner=fake.command,probe=fake.probe,sleep=lambda _:None,**kw)

with tempfile.TemporaryDirectory() as d:
    cid,old,geo=make_saved(Path(d))
    fake=Fake(translated=160)
    result=call(fake,cid,old,geo)
    assert result["status"]=="verified",result
    assert fake.commands==["resize set 500 px 360 px","move absolute position 1260 px 80 px"]
    assert fake.window()[2]["rect"]==rect(1260,80,500,360)
    assert not MoveJournal(suggested_path()).pending()
    assert call(fake,cid,old,geo)["status"]=="already" and len(fake.commands)==2
    f=Fake(in_other=True)
    result=call(f,cid,old,geo);assert result["status"]=="verified",result
    assert f.commands==["move container to output HDMI-A-1","resize set 500 px 360 px","move absolute position 1100 px 80 px"]
    f=Fake(inactive_target=True)
    assert call(f,cid,old,geo)["status"]=="verified",f.commands
    assert f.commands==["resize set 500 px 360 px","move absolute position 1100 px 80 px","move --no-auto-back-and-forth container to workspace 2"]
    assert f.window()[0]["name"]=="2" and f.window()[2]["rect"]==rect(1100,80,500,360)
    # Cold unique app initially tiled: existing tiled state refuses, newly
    # launched exact app may switch to saved floating with one operation.
    f=Fake(floating=False,in_other=True)
    assert call(f,cid,old,geo)["status"]=="unavailable" and not f.commands
    assert call(f,cid,old,geo,allow_cold_float=True)["status"]=="verified",f.commands
    assert f.commands[0]=="floating enable"
    # No ambiguous or stale session command, no monitor scale changes,
    # fit/clamping policy never guesses.
    f=Fake(duplicate=True);assert call(f,cid,old,geo)["status"]=="unavailable" and not f.commands
    f=Fake();f.state[0][1]["scale"]=1.25
    assert call(f,cid,old,geo)["status"]=="unavailable" and not f.commands
    f=Fake();f.state[0][1]["rect"]["width"]=300
    assert call(f,cid,old,geo)["status"]=="unavailable" and not f.commands
    altered=copy.deepcopy(geo);altered["windows"][0]["rect"]["x"]+=1
    f=Fake();assert call(f,cid,old,altered)["status"]=="unavailable" and not f.commands
    # Same normal CLI orchestrator uses the geometry path and exact outcome.
    f=Fake()
    result=restore_checkpoint(cid,read_runner=f.read,command_runner=f.command,
        geometry_adapter=lambda *args,**kwargs:restore_floating(*args,**kwargs,probe=f.probe),
        sleep=lambda _:None)
    assert result["geometry_counts"]["verified"]==2 and result["status"]=="complete",result
with tempfile.TemporaryDirectory() as d:
    cid,old,geo=make_saved(Path(d));f=Fake();f.no_effect=True
    result=call(f,cid,old,geo);assert result["status"]=="uncertain",result
    pending=MoveJournal(suggested_path()).pending()
    assert len(pending)==1 and pending[0]["before"]["target_rect"]==rect(1100,80,500,360)
    assert len(f.commands)==1
    review=review_interruptions(journal=MoveJournal(suggested_path()),read_runner=f.read)
    assert review["items"][0]["advisory_state"]=="floating_geometry_requires_manual_review"
    assert review["items"][0]["target_rect"]==rect(1100,80,500,360)
    again=restore_checkpoint(cid,read_runner=f.read,command_runner=f.command)
    assert again["status"]=="needs_attention" and len(f.commands)==1
with tempfile.TemporaryDirectory() as d:
    cid,old,geo=make_saved(Path(d));f=Fake();f.change_session=True
    result=call(f,cid,old,geo);assert result["status"]=="uncertain" and len(f.commands)==1
print("ORDINARY_GEOMETRY_PASS exact current unique size/location, translated monitor, cold float, no duplicate/scale/clamp/replay, durable review")
