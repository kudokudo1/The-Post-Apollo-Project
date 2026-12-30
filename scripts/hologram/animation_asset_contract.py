"""Strict bounded Magick Animation Studio authoring document; no runtime adapter."""
import copy

DOMAIN="authoring-animation"
KIND="hologram-animation"
TRACKS=("opacity","scale","x","y","rotation")
BOUNDS={"opacity":(0,1000),"scale":(100,2000),"x":(-1000,1000),"y":(-1000,1000),"rotation":(-360,360)}
EASINGS=("linear","in-quad","out-cubic","in-out-quad","hold")

def integer(value,lo,hi):
    return type(value) is int and lo<=value<=hi

def normalize(doc,owner,saved=True):
    owner.require(type(doc) is dict and type(doc.get("version")) is int
        and ((doc["version"]==1 and owner.keys(doc,"kind","version","id","revision","recipe")) or
             (doc["version"]==2 and owner.keys(doc,"kind","version","id","revision","recipe","origin")))
        and doc["kind"]==KIND
        and owner.valid_id(doc["id"]) and doc["id"]!=owner.ORIGINAL
        and owner.integer(doc["revision"]) and (not saved or doc["revision"]>0),"INVALID_ANIMATION_DOCUMENT")
    if doc["version"]==2:
        o=doc["origin"]
        owner.require(owner.keys(o,"id","event","sourceRevision","configRevision")
            and o["id"] in ("sway-default","sway-crt","sway-inherit") and o["event"] in ("open","close","move","resize")
            and not (o["id"]=="sway-crt" and o["event"] in ("open","close"))
            and o["sourceRevision"]=="6592ad5f" and o["configRevision"]=="2a6e0bf4","INVALID_ANIMATION_ORIGIN")
    recipe=doc["recipe"]
    owner.require(owner.keys(recipe,"version","durationMs","tracks") and type(recipe["version"]) is int
        and recipe["version"]==1 and integer(recipe["durationMs"],100,5000)
        and owner.keys(recipe["tracks"],*TRACKS),"INVALID_ANIMATION_RECIPE")
    for track in TRACKS:
        rows=recipe["tracks"][track]
        owner.require(type(rows) is list and 2<=len(rows)<=12,"INVALID_ANIMATION_TRACK")
        last=-1
        for row in rows:
            owner.require(owner.keys(row,"time","value","easing") and integer(row["time"],0,1000)
                and row["time"]>last and integer(row["value"],*BOUNDS[track])
                and row["easing"] in EASINGS,"INVALID_ANIMATION_KEY")
            last=row["time"]
        owner.require(rows[0]["time"]==0 and last==1000,"INVALID_ANIMATION_ENDPOINTS")
    return copy.deepcopy(doc)

def reserved_id(value):
    return value in ("animation-studio","swaypx-default","swaypx-crt","swaypx-inherit","weather-module-motion")

def reserved_name(value,owner):
    return owner.display_key(value) in {owner.display_key(name) for name in
        ("Animation Studio","SwayPX Default","SwayPX CRT","SwayPX Inherit","Weather module motion")}
