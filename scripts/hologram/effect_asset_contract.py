"""Strict local Effects Studio layered timeline; no live target."""
import copy,re
import animation_asset_contract as motion
DOMAIN="authoring-effects"
KIND="hologram-effects"
BOUNDS={"glow":{"opacity":(0,1000),"spread":(1,20)},
    "flash":{"opacity":(0,700),"durationMs":(300,1500)},
    "glitter":{"opacity":(0,1000),"count":(1,10),"durationMs":(300,1800)},
    "sound":{"atMs":(0,1500)},"wear":{"startMs":(0,1500),"exposureSteps":(1,12),"stepMs":(80,500)}}
TIMED=copy.deepcopy(BOUNDS)
TIMED["glow"].update(startMs=(0,5000),durationMs=(0,5000))
TIMED["flash"]["startMs"]=(0,5000);TIMED["glitter"]["startMs"]=(0,5000)
TIMED["sound"]["atMs"]=(0,5000);TIMED["wear"]["startMs"]=(0,5000)
TIMED["light"]={"startMs":(0,5000),"durationMs":(100,5000),"azimuth":(0,359),"elevation":(10,85),"intensity":(0,200),"distance":(40,400)}
TIMED["distortion"]={"startMs":(0,5000),"durationMs":(100,5000),"strength":(0,1000),"frequency":(1,12),"centerX":(0,1000),"centerY":(0,1000)}
def integer(v,lo,hi):return type(v) is int and lo<=v<=hi
def normalize(doc,owner,saved=True):
    owner.require(owner.keys(doc,"kind","version","id","revision","recipe") and doc["kind"]==KIND
        and type(doc["version"]) is int and doc["version"]==1 and owner.valid_id(doc["id"]) and doc["id"]!=owner.ORIGINAL
        and owner.integer(doc["revision"]) and (not saved or doc["revision"]>0),"INVALID_EFFECT_DOCUMENT")
    r=doc["recipe"]
    owner.require(type(r) is dict and type(r.get("version")) is int and r["version"] in (2,3),"INVALID_EFFECT_RECIPE")
    spec=BOUNDS if r["version"]==2 else TIMED
    owner.require(owner.keys(r,"version",*spec,*(("motion",) if r["version"]==3 else ())),"INVALID_EFFECT_RECIPE")
    for kind,bounds in spec.items():
        value=r[kind];fields=("tone",) if kind=="sound" else ("material",) if kind=="wear" else ("kind","color") if kind=="light" else ("kind","easing") if kind=="distortion" else ("color",)
        owner.require(owner.keys(value,"enabled",*fields,*bounds) and type(value["enabled"]) is bool
            and all(integer(value[k],*limits) for k,limits in bounds.items()),"INVALID_EFFECT_LAYER")
        if kind=="sound":ok=value["tone"] in ("hover","press")
        elif kind=="wear":ok=value["material"] in ("plastic","fur")
        elif kind=="distortion":ok=value["kind"] in ("glitch","ripple","twist","burst","manifest") and value["easing"] in ("linear","smooth","out")
        else:ok=type(value["color"]) is str and re.fullmatch(r"#[0-9A-F]{6}",value["color"]) is not None and (kind!="light" or value["kind"] in ("point","directional"))
        owner.require(ok,"INVALID_EFFECT_SOURCE")
    if r["version"]==3:
        if r["motion"] is not None:
            m=r["motion"];owner.require(owner.keys(m,"recipe","origin"),"INVALID_EFFECT_MOTION")
            d={"kind":motion.KIND,"version":2 if m["origin"] is not None else 1,"id":"composition-motion","revision":0,"recipe":m["recipe"]}
            if m["origin"] is not None:d["origin"]=m["origin"]
            motion.normalize(d,owner,saved=False)
        windows=[]
        for kind in ("light","distortion","wear"):
            v=r[kind]
            if v["enabled"]:
                end=v["startMs"]+(2*v["exposureSteps"]*v["stepMs"] if kind=="wear" else v["durationMs"])
                windows.append((v["startMs"],end))
        owner.require(not any(a[0]<b[1] and b[0]<a[1] for i,a in enumerate(windows) for b in windows[i+1:]),"INVALID_EFFECT_FACE_OVERLAP")
        if r["motion"] is not None:
            ends=[300]
            for k in ("glow","flash","glitter"):
                e=r[k]
                if e["enabled"]:ends.append(e["startMs"]+(e["durationMs"] or 300))
            if r["sound"]["enabled"]:ends.append(r["sound"]["atMs"]+100)
            ends.extend(b for a,b in windows)
            owner.require(max(ends)<=r["motion"]["recipe"]["durationMs"],"INVALID_EFFECT_MOTION_DURATION")
    return copy.deepcopy(doc)
def reserved_id(value):return value in ("effects-studio","chassis-halo","text-hash","prism-border","prism-text","apollo-hub-glint","manifest-fx")
def reserved_name(value,owner):
    return owner.display_key(value) in {owner.display_key(n) for n in ("Effects Studio","Chassis halo","Text hash","Prism border","Prism text","Apollo Hub glint","Manifest FX")}

