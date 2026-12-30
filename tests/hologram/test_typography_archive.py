#!/usr/bin/env python3
import copy,os,sys,tempfile
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[2]/"scripts/hologram"))
import profile_store_candidate as owner
import creation_archive as archive
import typography_preset_contract as contract

d={"version":1,"id":"typography-draft","revision":0,"kind":contract.KIND,
   "font":{"kind":"installed","family":"Fixture Family","pixelSize":23,"bold":True,"italic":False},
   "ink":{"plain":"#4231CC","styled":"#1322FF"},"halo":{"mode":"solid","color":"#FF3511","strengthPercent":147}}
def reject(fn,reason):
    try:fn()
    except owner.Rejected as e:assert str(e)==reason,(str(e),reason)
    else:raise AssertionError(reason)
for change in ({"font":{**d["font"],"kind":"imported"}},{"ink":{**d["ink"],"plain":"path"}},
               {"halo":{**d["halo"],"mode":"spectral"}},{"unknown":True}):
    invalid={**d,**change}
    try:contract.normalize(invalid,owner,saved=False)
    except owner.Rejected:pass
    else:raise AssertionError("invalid accepted")
with tempfile.TemporaryDirectory(prefix="typography-archive-") as temp:
    os.environ["XDG_DATA_HOME"]=temp
    path=archive.root_path()
    first=archive.read_snapshot(path)
    assert first["userStatus"]=="empty" and not Path(path).exists()
    def save(snap,name,draft=d,source=None):
        return archive.save_asset(path,{"operation":"save-asset","domain":contract.DOMAIN,
            "displayName":name,"draft":draft,"sourceRef":source,"expected":snap["archiveReceipt"]})
    a=save(first,"Fixture Typography")
    ref=a["published"]
    assert ref["revision"]==1 and a["document"]["ink"]==d["ink"]
    snap=archive.read_snapshot(path)
    assert snap["assets"][contract.DOMAIN][0]["name"]=="Fixture Typography"
    revised=copy.deepcopy(d);revised["font"]["pixelSize"]=30
    b=save(snap,"Fixture Typography",revised,ref)
    latest=b["published"]
    assert latest["id"]==ref["id"] and latest["revision"]==2
    assert owner.run(path,{"operation":"open","ref":ref})["document"]["font"]["pixelSize"]==23
    assert owner.run(path,{"operation":"open","ref":latest})["document"]["font"]["pixelSize"]==30
    snap=archive.read_snapshot(path)
    assert len(snap["assets"][contract.DOMAIN])==1
    c=save(snap,"Fixture Typography Copy",revised,latest)
    assert c["published"]["id"]!=ref["id"] and c["published"]["revision"]==1
    # Same existing owner and state-format registry can admit both families.
    material={"kind":"hologram-material","version":1,"id":"material-draft","revision":0,
        "recipe":{"version":2,"layers":[{"id":"layer-1","pattern":"copper","density":640,"strength":760,
          "mottle":700,"angle":0,"opacity":1000,"scale":100,"bend":0,"seed":37,"tintHue":27,
          "tintStrength":0,"oxidation":537,"pixelArt":True}]},"origin":"copper","ingredients":[],
        "selectedLayerId":"layer-1","inspection":{"reliefEnabled":True,
          "relief":{"height":36,"tilt":38,"lightAngle":315,"lightElevation":48,"gloss":22},
          "water":{"enabled":False,"settings":{"speed":100,"amplitude":75,"flow":85},"phase":0,"geometry":"body"},
          "caustic":{"enabled":False,"settings":{"speed":100,"amplitude":85,"flow":65},"phase":0}}}
    m=archive.save_asset(path,{"operation":"save-asset","domain":"authoring-material",
        "displayName":"Fixture Typography","draft":material,"sourceRef":None,
        "expected":c["snapshot"]["archiveReceipt"]})
    assert m["published"]["domain"]=="authoring-material"
    now=archive.read_snapshot(path)
    assert len(now["assets"][contract.DOMAIN])==2 and len(now["assets"]["authoring-material"])==1
    assert archive.run({"operation":"open-asset","ref":latest})["entry"]["document"]["font"]["pixelSize"]==30
    reject(lambda:archive.run({"operation":"open-asset","ref":ref}),"STALE_SOURCE")
    reject(lambda:save(snap,"Fixture Typography",revised,latest),"STALE_STATE")
    state=owner.run(path,{"operation":"state"})["state"]
    assert state["format"]==7
    assert state["activeAppearance"]["id"]==owner.ORIGINAL and state["activeAppearance"]["revision"]==0
    assert not state["profiles"]["colors"] and not state["profiles"]["authoring-look"]
print("TYPOGRAPHY_OWNER_PASS exact recipe, stable revision, Save As, restart, immutable original, non-active")
