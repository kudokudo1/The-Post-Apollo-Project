"""Strict, non-activating authored Material data. No import paths or commands."""
import copy
import math
import widget_look_contract as texture
DOMAIN="authoring-material"
KIND="hologram-material"
FACTORY={
    "plastic":"Original Plastic","fur":"Fur","sand":"Sand","metal":"Brushed Metal",
    "water":"Water Ripples","shallow-water":"Shallow Water","paint":"Paint",
    "leopard":"Leopard Print","zebra":"Zebra Print","tiger":"Tiger Print","cow":"Cow Print",
    "honeycomb":"Honeycomb","viscous-drip":"Viscous Drip","wood":"Wood Grain",
    "rubber":"Rubber","aluminum":"PX-6 Aluminum","leather":"Leather","paper":"Paper",
    "apollo-purple-plastic":"Apollo Purple","post-apollo-black-plastic":"Post Apollo Black","copper":"Copper"}
RELIEF={"height":(-100,100),"tilt":(0,70),"lightAngle":(0,359),"lightElevation":(10,85),"gloss":(0,100)}
MOTION={"speed":(10,200),"amplitude":(0,100),"flow":(0,100)}
def reserved_id(ident):return ident in FACTORY
def reserved_name(title,owner):return any(owner.display_key(title)==owner.display_key(v) for v in FACTORY.values())
def integers(value,bounds,owner):
    return owner.keys(value,*bounds) and all(type(value[k]) is int and lo<=value[k]<=hi for k,(lo,hi) in bounds.items())
def motion(value,owner,water):
    fields=("enabled","settings","phase")+(("geometry",) if water else ())
    return (owner.keys(value,*fields) and type(value["enabled"]) is bool and integers(value["settings"],MOTION,owner)
        and type(value["phase"]) in (int,float) and math.isfinite(value["phase"]) and 0<=value["phase"]<=100000
        and (not water or value["geometry"] in ("surface","body")))
def normalize(doc,owner,saved=True):
    owner.require(owner.keys(doc,"kind","version","id","revision","recipe","origin","ingredients","selectedLayerId","inspection")
        and doc["kind"]==KIND and type(doc["version"]) is int and doc["version"]==1 and owner.valid_id(doc["id"])
        and owner.integer(doc["revision"]) and (doc["revision"]>0 if saved else doc["revision"]==0),"INVALID_MATERIAL_DOCUMENT")
    recipe=texture.normalize_recipe(doc["recipe"],owner)
    origin=doc["origin"]
    owner.require(origin is None or type(origin) is str and origin in FACTORY,"INVALID_MATERIAL_ORIGIN")
    ingredients=doc["ingredients"]
    owner.require(type(ingredients) is list and len(ingredients)<=4,"INVALID_MATERIAL_INGREDIENTS")
    for item in ingredients:
        owner.require((owner.keys(item,"kind","id") and item["kind"]=="factory" and type(item["id"]) is str and item["id"] in FACTORY)
            or (owner.keys(item,"kind","ref") and item["kind"]=="asset" and owner.valid_ref(item["ref"],DOMAIN)),"INVALID_MATERIAL_INGREDIENTS")
    owner.require(type(doc["selectedLayerId"]) is str and doc["selectedLayerId"] in [l["id"] for l in recipe["layers"]],"INVALID_MATERIAL_LAYER")
    view=doc["inspection"]
    owner.require(owner.keys(view,"reliefEnabled","relief","water","caustic") and type(view["reliefEnabled"]) is bool
        and integers(view["relief"],RELIEF,owner) and motion(view["water"],owner,True) and motion(view["caustic"],owner,False),
        "INVALID_MATERIAL_INSPECTION")
    return copy.deepcopy(doc)

def references(doc):return [item["ref"] for item in doc["ingredients"] if item["kind"]=="asset"]
