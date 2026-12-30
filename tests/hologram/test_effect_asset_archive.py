#!/usr/bin/env python3
import copy,sys,tempfile,os
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[2]/"scripts/hologram"))
import profile_store_candidate as owner
import creation_archive as archive
import effect_asset_contract as effects
def rejected(fn,reason):
    try:fn()
    except owner.Rejected as e:assert str(e)==reason,(str(e),reason)
    else:raise AssertionError(reason)
def document():
    return dict(kind=effects.KIND,version=1,id="effects-draft",revision=0,recipe=dict(version=2,
        glow=dict(enabled=True,color="#00FFFF",opacity=725,spread=10),
        flash=dict(enabled=True,color="#FFD94A",opacity=400,durationMs=450),
        glitter=dict(enabled=True,color="#FF00FF",opacity=700,count=5,durationMs=650),
        sound=dict(enabled=True,tone="press",atMs=150),wear=dict(enabled=True,material="fur",startMs=0,exposureSteps=3,stepMs=180)))
with tempfile.TemporaryDirectory(prefix="effects-owner-") as folder:
    os.environ["XDG_DATA_HOME"]=folder
    path=Path(folder)/"post-apollo"/"hologram"
    empty=archive.run({"operation":"read"})["snapshot"]
    assert empty["assets"][effects.DOMAIN]==[] and not path.exists()
    def save(title,draft,expected,source=None):
        return archive.run({"operation":"save-asset","domain":effects.DOMAIN,"displayName":title,"draft":draft,"sourceRef":source,"expected":expected})
    original=document()
    rejected(lambda:save("Effects Studio",original,None),"IMMUTABLE_FACTORY")
    bad=copy.deepcopy(original);bad["recipe"]["flash"]["opacity"]=701
    rejected(lambda:save("Bad",bad,None),"INVALID_EFFECT_LAYER")
    bad=copy.deepcopy(original);bad["recipe"]["sound"]["tone"]="arbitrary-file"
    rejected(lambda:save("Bad",bad,None),"INVALID_EFFECT_SOURCE")
    bad=copy.deepcopy(original);bad["recipe"]["wear"]["exposureSteps"]=True
    rejected(lambda:save("Bad",bad,None),"INVALID_EFFECT_LAYER")
    assert not path.exists()
    first=save("Aurora Effect",original,None)
    ref=first["published"];expected=first["snapshot"]["archiveReceipt"]
    assert ref["revision"]==1 and len(first["snapshot"]["assets"][effects.DOMAIN])==1
    assert first["snapshot"]["assets"][effects.DOMAIN][0]["activeEligible"] is False
    read=archive.run({"operation":"open-asset","ref":ref})["entry"]["document"]
    assert {**read,"id":"effects-draft","revision":0}==original
    state=owner.run(str(path),{"operation":"state"});active=state["state"]["activeAppearance"]
    revised=copy.deepcopy(original);revised["recipe"]["glow"]["spread"]=12
    second=save("Aurora Effect",revised,expected,ref)
    assert second["published"]["id"]==ref["id"] and second["published"]["revision"]==2
    assert owner.run(str(path),{"operation":"open","ref":ref})["document"]==read
    rejected(lambda:archive.run({"operation":"open-asset","ref":ref}),"STALE_SOURCE")
    third=save("Aurora Second",original,second["snapshot"]["archiveReceipt"],second["published"])
    assert third["published"]["id"]!=ref["id"]
    result=owner.run(str(path),{"operation":"state"})
    assert result["state"]["activeAppearance"]==active and result["state"]["generation"]==3
    composed=copy.deepcopy(original);r=composed["recipe"];r["version"]=3
    r["glow"].update(startMs=0,durationMs=720);r["flash"].update(startMs=850,durationMs=400)
    r["glitter"].update(startMs=950,durationMs=650);r["sound"]["atMs"]=920
    r["wear"].update(startMs=1530,exposureSteps=1,stepMs=100)
    r["light"]={"enabled":True,"kind":"point","color":"#F2BE4E","startMs":1030,"durationMs":500,"azimuth":300,"elevation":52,"intensity":160,"distance":100}
    r["distortion"]={"enabled":True,"kind":"manifest","easing":"smooth","startMs":180,"durationMs":850,"strength":650,"frequency":5,"centerX":500,"centerY":500}
    r["motion"]={"origin":None,"recipe":{"version":1,"durationMs":1800,"tracks":{
        k:[{"time":0,"value":v,"easing":"linear"},{"time":1000,"value":end,"easing":"out-cubic"}]
        for k,v,end in [("opacity",0,1000),("scale",100,1000),("x",0,0),("y",0,0),("rotation",0,0)]}}}
    for field,change,reason in (("light",{"startMs":500},"INVALID_EFFECT_FACE_OVERLAP"),
        ("distortion",{"kind":"arbitrary"},"INVALID_EFFECT_SOURCE")):
        bad=copy.deepcopy(composed);bad["recipe"][field].update(change)
        rejected(lambda:save("Bad composition",bad,third["snapshot"]["archiveReceipt"]),reason)
    bad=copy.deepcopy(composed);bad["recipe"]["motion"]["recipe"]["durationMs"]=500
    rejected(lambda:save("Bad motion",bad,third["snapshot"]["archiveReceipt"]),"INVALID_EFFECT_MOTION_DURATION")
    fourth=save("Manifest study",composed,third["snapshot"]["archiveReceipt"])
    assert archive.run({"operation":"open-asset","ref":fourth["published"]})["entry"]["document"]["recipe"]==r
    assert owner.run(str(path),{"operation":"state"})["state"]["activeAppearance"]==active
print("EFFECT_ASSET_OWNER_PASS")
