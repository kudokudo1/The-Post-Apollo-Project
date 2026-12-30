#!/usr/bin/env python3
import copy,sys,tempfile,os
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[2]/"scripts/hologram"))
import profile_store_candidate as owner
import creation_archive as archive
import animation_asset_contract as animation
def rejected(fn,reason):
    try:fn()
    except owner.Rejected as e:assert str(e)==reason,(str(e),reason)
    else:raise AssertionError(reason)
def document():
    tracks={k:[dict(time=0,value=1000 if k in ("opacity","scale") else 0,easing="linear"),dict(time=1000,value=1000 if k in ("opacity","scale") else 0,easing="linear")] for k in animation.TRACKS}
    tracks["rotation"].insert(1,dict(time=530,value=118,easing="hold"))
    return dict(kind=animation.KIND,version=1,id="animation-draft",revision=0,recipe=dict(version=1,durationMs=3200,tracks=tracks))
with tempfile.TemporaryDirectory(prefix="animation-owner-") as folder:
    os.environ["XDG_DATA_HOME"]=folder
    path=Path(folder)/"post-apollo"/"hologram"
    empty=archive.run({"operation":"read"})["snapshot"]
    assert empty["assets"][animation.DOMAIN]==[] and not path.exists()
    def save(title,draft,expected,source=None):
        return archive.run({"operation":"save-asset","domain":animation.DOMAIN,"displayName":title,"draft":draft,"sourceRef":source,"expected":expected})
    original=document()
    rejected(lambda:save("Animation Studio",original,None),"IMMUTABLE_FACTORY")
    bad=copy.deepcopy(original);bad["recipe"]["tracks"]["rotation"][1]["value"]=True
    rejected(lambda:save("Bad",bad,None),"INVALID_ANIMATION_KEY")
    bad=copy.deepcopy(original);bad["recipe"]["tracks"]["rotation"][1]["time"]=1000
    rejected(lambda:save("Bad",bad,None),"INVALID_ANIMATION_KEY")
    bad=copy.deepcopy(original);bad["recipe"]["tracks"]["opacity"][0]["time"]=1
    rejected(lambda:save("Bad",bad,None),"INVALID_ANIMATION_ENDPOINTS")
    assert not path.exists()
    first=save("Orbit Widget",original,None)
    ref=first["published"];expected=first["snapshot"]["archiveReceipt"]
    assert ref["revision"]==1 and len(first["snapshot"]["assets"][animation.DOMAIN])==1
    assert first["snapshot"]["assets"][animation.DOMAIN][0]["activeEligible"] is False
    read=archive.run({"operation":"open-asset","ref":ref})["entry"]["document"]
    assert {**read,"id":"animation-draft","revision":0}==original
    state=owner.run(str(path),{"operation":"state"});active=state["state"]["activeAppearance"]
    assert state["state"]["format"]==7
    revised=copy.deepcopy(original);revised["recipe"]["durationMs"]=4000
    second=save("Orbit Widget",revised,expected,ref)
    assert second["published"]["id"]==ref["id"] and second["published"]["revision"]==2
    assert owner.run(str(path),{"operation":"open","ref":ref})["document"]==read
    rejected(lambda:archive.run({"operation":"open-asset","ref":ref}),"STALE_SOURCE")
    third=save("Orbit Fast",original,second["snapshot"]["archiveReceipt"],second["published"])
    assert third["published"]["id"]!=ref["id"]
    result=owner.run(str(path),{"operation":"state"})
    assert result["state"]["activeAppearance"]==active and result["state"]["generation"]==3
    derived=copy.deepcopy(original);derived["version"]=2
    derived["origin"]={"id":"sway-default","event":"open","sourceRevision":"6592ad5f","configRevision":"2a6e0bf4"}
    bad=copy.deepcopy(derived);bad["origin"]["id"]="sway-crt"
    rejected(lambda:save("Bad origin",bad,third["snapshot"]["archiveReceipt"]),"INVALID_ANIMATION_ORIGIN")
    fourth=save("Native derived",derived,third["snapshot"]["archiveReceipt"],None)
    assert fourth["published"]["version"]==2
    exact=archive.run({"operation":"open-asset","ref":fourth["published"]})["entry"]["document"]
    assert exact["origin"]==derived["origin"] and exact["recipe"]==derived["recipe"]
    assert owner.run(str(path),{"operation":"open","ref":ref})["document"]==read
print("ANIMATION_ASSET_OWNER_PASS")
