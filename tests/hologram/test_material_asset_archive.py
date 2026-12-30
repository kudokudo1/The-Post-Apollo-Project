#!/usr/bin/env python3
import copy,sys,tempfile,os
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[2]/"scripts/hologram"))
import profile_store_candidate as owner
import creation_archive as archive
import material_asset_contract as material
def rejected(fn,reason):
    try:fn()
    except owner.Rejected as e:assert str(e)==reason,(str(e),reason)
    else:raise AssertionError(reason)
def document():
    layer=dict(id="layer-1",pattern="copper",density=640,strength=760,mottle=700,angle=0,opacity=1000,
        scale=100,bend=0,seed=37,tintHue=27,tintStrength=0,oxidation=537,pixelArt=True)
    return dict(kind=material.KIND,version=1,id="material-draft",revision=0,recipe={"version":2,"layers":[layer]},
        origin="copper",ingredients=[],selectedLayerId="layer-1",inspection={
        "reliefEnabled":True,"relief":{"height":36,"tilt":38,"lightAngle":315,"lightElevation":48,"gloss":22},
        "water":{"enabled":True,"settings":{"speed":100,"amplitude":75,"flow":85},"phase":1.375,"geometry":"body"},
        "caustic":{"enabled":False,"settings":{"speed":100,"amplitude":85,"flow":65},"phase":0}})
with tempfile.TemporaryDirectory(prefix="material-owner-") as folder:
    os.environ["XDG_DATA_HOME"]=folder
    path=Path(folder)/"post-apollo"/"hologram"
    empty=archive.run({"operation":"read"})["snapshot"]
    assert empty["assets"][material.DOMAIN]==[] and not path.exists()
    def save(title,draft,expected,source=None):
        return archive.run({"operation":"save-asset","domain":material.DOMAIN,"displayName":title,
            "draft":draft,"sourceRef":source,"expected":expected})
    original=document()
    rejected(lambda:save("Copper",original,None),"IMMUTABLE_FACTORY")
    bad=copy.deepcopy(original);bad["recipe"]["layers"][0]["oxidation"]=1001
    rejected(lambda:save("Weathered",bad,None),"INVALID_LOOK_TEXTURE")
    assert not path.exists()
    first=save("Weathered Copper",original,None)
    ref=first["published"];expected=first["snapshot"]["archiveReceipt"]
    assert ref["revision"]==1 and len(first["snapshot"]["assets"][material.DOMAIN])==1
    assert first["snapshot"]["assets"][material.DOMAIN][0]["activeEligible"] is False
    read=archive.run({"operation":"open-asset","ref":ref})["entry"]["document"]
    assert {**read,"id":"material-draft","revision":0}==original
    state=owner.run(str(path),{"operation":"state"});active=state["state"]["activeAppearance"]
    assert state["state"]["format"]==7
    revised=copy.deepcopy(original);revised["recipe"]["layers"][0]["oxidation"]=805
    second=save("Weathered Copper",revised,expected,ref)
    assert second["published"]["id"]==ref["id"] and second["published"]["revision"]==2
    assert owner.run(str(path),{"operation":"open","ref":ref})["document"]==read
    rejected(lambda:archive.run({"operation":"open-asset","ref":ref}),"STALE_SOURCE")
    combined=copy.deepcopy(revised);combined["ingredients"]=[{"kind":"asset","ref":ref},{"kind":"factory","id":"wood"}]
    third=save("Forest Alloy",combined,second["snapshot"]["archiveReceipt"],second["published"])
    assert third["published"]["id"]!=ref["id"] and third["published"]["revision"]==1
    assert third["document"]["ingredients"]==combined["ingredients"]
    stale=copy.deepcopy(combined);stale["ingredients"][0]["ref"]["sha256"]="0"*64
    rejected(lambda:save("Bad",stale,third["snapshot"]["archiveReceipt"]),"UNKNOWN_REFERENCE")
    result=owner.run(str(path),{"operation":"state"})
    assert result["state"]["activeAppearance"]==active and result["state"]["generation"]==3
    assert result["state"]["format"]==7
print("MATERIAL_ASSET_OWNER_PASS")
