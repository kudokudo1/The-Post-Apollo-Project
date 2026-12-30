"""Strict local Effects Studio layer recipe; no live event target."""
import copy,re
DOMAIN="authoring-effects"
KIND="hologram-effects"
BOUNDS={"glow":{"opacity":(0,1000),"spread":(1,20)},
    "flash":{"opacity":(0,700),"durationMs":(300,1500)},
    "glitter":{"opacity":(0,1000),"count":(1,10),"durationMs":(300,1800)},
    "sound":{"atMs":(0,1500)},"wear":{"startMs":(0,1500),"exposureSteps":(1,12),"stepMs":(80,500)}}
def integer(v,lo,hi):return type(v) is int and lo<=v<=hi
def normalize(doc,owner,saved=True):
    owner.require(owner.keys(doc,"kind","version","id","revision","recipe") and doc["kind"]==KIND
        and type(doc["version"]) is int and doc["version"]==1 and owner.valid_id(doc["id"]) and doc["id"]!=owner.ORIGINAL
        and owner.integer(doc["revision"]) and (not saved or doc["revision"]>0),"INVALID_EFFECT_DOCUMENT")
    r=doc["recipe"]
    owner.require(owner.keys(r,"version",*BOUNDS) and type(r["version"]) is int and r["version"]==2,"INVALID_EFFECT_RECIPE")
    for kind,bounds in BOUNDS.items():
        value=r[kind];field="tone" if kind=="sound" else "material" if kind=="wear" else "color"
        owner.require(owner.keys(value,"enabled",field,*bounds) and type(value["enabled"]) is bool
            and all(integer(value[k],*limits) for k,limits in bounds.items()),"INVALID_EFFECT_LAYER")
        v=value[field]
        owner.require(v in ("hover","press") if kind=="sound" else v in ("plastic","fur") if kind=="wear"
            else type(v) is str and re.fullmatch(r"#[0-9A-F]{6}",v) is not None,"INVALID_EFFECT_SOURCE")
    return copy.deepcopy(doc)
def reserved_id(value):return value in ("effects-studio","chassis-halo","text-hash","prism-border","prism-text","apollo-hub-glint")
def reserved_name(value,owner):
    return owner.display_key(value) in {owner.display_key(n) for n in ("Effects Studio","Chassis halo","Text hash","Prism border","Prism text","Apollo Hub glint")}
