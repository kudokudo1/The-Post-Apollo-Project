"""Validated non-activating composed look data, owned by Hologram's revision store.

No filesystem writes, render commands, activation, or unsupported layer omission.
"""
import copy
import re
from pathlib import Path

ROOT="original-post-apollo-shared-widget-look"
LOOK_DOMAIN="authoring-look"
PALETTE_PREFIX="look-palette-"
SEED=Path(__file__).resolve().parents[2]/"services/hologram/OriginalWidgetLook.json"
PATTERNS=("grain","fibers","waves","cells","speckles","scratches","drips","wood","rubber","aluminum","leather","paper","plastic-purple","plastic-black","caustics","paint","leopard","zebra","tiger","cow","copper")
LIMITS={"density":(0,1000),"strength":(0,1000),"mottle":(0,1000),
        "angle":(0,359),"opacity":(0,1000),"scale":(25,300),"bend":(0,1000),
        "seed":(0,9999),"tintHue":(0,359),"tintStrength":(0,1000)}

def internal_palette_id(value):
    return isinstance(value,str) and re.fullmatch(r"look-palette-[0-9a-f]{32}",value) is not None

def root(owner):
    doc=owner.parse(SEED.read_bytes(),owner.MAX_PACKAGE)
    owner.require(doc["kind"]=="hologram-widget-look-candidate" and doc["id"]==ROOT
        and doc["version"]==1 and doc["revision"]==0
        and doc["sections"]["color"]==owner.reference("colors",owner.seed_palette(2)),
        "INVALID_LOOK_ROOT")
    return doc

def parent(owner):
    seed=root(owner)
    return {"id":seed["id"],"version":seed["version"],"revision":seed["revision"],
            "color":seed["sections"]["color"]}

def integer(n,lo,hi):
    return type(n) is int and lo<=n<=hi

PALETTE_TINT_PATTERNS=("aluminum","plastic-purple","plastic-black","paint")
PALETTE_ROLES=("red","orange","yellow","green","omnitrix","cyan","blue","magenta","rose","purple","white","black","dark")
def normalize_recipe(recipe,owner):
    owner.require(owner.keys(recipe,"version","layers") and type(recipe["version"]) is int
        and recipe["version"] in (2,3) and type(recipe["layers"]) is list
        and 1<=len(recipe["layers"])<=4,"INVALID_LOOK_TEXTURE")
    ids=set();tints=0
    for layer in recipe["layers"]:
        copper=type(layer) is dict and layer.get("pattern")=="copper"
        extra=("oxidation","pixelArt") if copper else ()
        if type(layer) is dict and "paletteTint" in layer:
            tint=layer["paletteTint"];tints+=1;extra=extra+("paletteTint",)
            owner.require(recipe["version"]==3 and layer.get("pattern") in PALETTE_TINT_PATTERNS
                and owner.keys(tint,"mode","swatchId","color","brightness","variation")
                and tint["mode"] in ("fixed","linked") and type(tint["swatchId"]) is str
                and re.fullmatch(r"[a-z][a-z0-9-]{0,63}",tint["swatchId"])
                and (tint["mode"]!="linked" or tint["swatchId"] in PALETTE_ROLES)
                and type(tint["color"]) is str and re.fullmatch(r"#[0-9A-F]{6}",tint["color"])
                and integer(tint["brightness"],-70,70) and integer(tint["variation"],0,40),"INVALID_LOOK_TEXTURE")
        owner.require(owner.keys(layer,"id","pattern",*LIMITS,*extra)
            and (not copper or (integer(layer["oxidation"],0,1000) and type(layer["pixelArt"]) is bool))
            and type(layer["id"]) is str and re.fullmatch(r"layer-[1-9][0-9]{0,8}",layer["id"])
            and layer["id"] not in ids and layer["pattern"] in PATTERNS
            and all(integer(layer[key],*limits) for key,limits in LIMITS.items()),"INVALID_LOOK_TEXTURE")
        ids.add(layer["id"])
    owner.require(recipe["version"]==2 or tints>0,"INVALID_LOOK_TEXTURE")
    return copy.deepcopy(recipe)

def validate_sections(obj,owner,saved):
    seed=root(owner)
    owner.require(owner.keys(obj,"kind","version","id","revision","scope","parent","sections","coverage")
        and obj["kind"]=="hologram-widget-look-candidate" and type(obj["version"]) is int and obj["version"]==1
        and owner.valid_id(obj["id"]) and obj["id"]!=ROOT and obj["id"]!=owner.ORIGINAL and not internal_palette_id(obj["id"])
        and owner.integer(obj["revision"]) and (not saved or obj["revision"]>0)
        and obj["scope"]==seed["scope"] and obj["parent"]==parent(owner)
        and obj["coverage"]==seed["coverage"],"INVALID_LOOK_DOCUMENT")
    sections=obj["sections"]
    owner.require(owner.keys(sections,"color","canvas","fonts","textures","fx")
        and sections["fx"]==seed["sections"]["fx"],"INVALID_LOOK_SECTIONS")
    canvas=sections["canvas"]; base=seed["sections"]["canvas"]
    owner.require(owner.keys(canvas,*base,"previewWidth","previewHeight")
        and all(type(canvas[k]) is type(base[k]) and canvas[k]==base[k] for k in base if k not in ("radius","chamferCut"))
        and integer(canvas["previewWidth"],80,640) and integer(canvas["previewHeight"],60,420),
        "INVALID_LOOK_CANVAS")
    m=min(canvas["previewWidth"],canvas["previewHeight"])//2
    owner.require(integer(canvas["radius"],0,m) and integer(canvas["chamferCut"],0,m)
        and not (canvas["radius"] and canvas["chamferCut"]),"INVALID_LOOK_CANVAS")
    font=sections["fonts"]
    roles=set(owner.seed_palette(2)["palette"])
    owner.require(owner.keys(font,"family","pixelSize","bold","italic","colorRole","previewGlow")
        and type(font["family"]) is str and len(font["family"])<=128
        and (font["family"]=="" or owner.authoring_text(font["family"],128))
        and integer(font["pixelSize"],8,48) and type(font["bold"]) is bool and type(font["italic"]) is bool
        and font["colorRole"] in roles|{"default"},"INVALID_LOOK_FONT")
    glow=font["previewGlow"]
    owner.require(owner.keys(glow,"strengthPercent","colorRole")
        and integer(glow["strengthPercent"],0,200) and glow["colorRole"] in roles|{"default"},
        "INVALID_LOOK_FONT_PREVIEW")
    texture=sections["textures"]
    owner.require(owner.keys(texture,"applied","recipe") and type(texture["applied"]) is bool
        and (texture["recipe"] is not None or not texture["applied"]),"INVALID_LOOK_TEXTURE")
    if texture["recipe"] is not None:normalize_recipe(texture["recipe"],owner)
    if saved:
        owner.require(owner.valid_ref(sections["color"],"colors") and sections["color"]["version"]==2,
            "INVALID_LOOK_COLOR_REFERENCE")
    else:
        color=sections["color"]
        owner.require(owner.keys(color,"kind","document") and color["kind"]=="unsaved-color-draft",
            "INVALID_LOOK_COLOR_DRAFT")
        owner.require(owner.normalize_color(color["document"])["version"]==2,"INVALID_LOOK_COLOR_DRAFT")
    normalized=copy.deepcopy(obj)
    normalized["scope"]=copy.deepcopy(seed["scope"])
    normalized["coverage"]=copy.deepcopy(seed["coverage"])
    normalized["parent"]=parent(owner)
    normalized["sections"]["fx"]=copy.deepcopy(seed["sections"]["fx"])
    return normalized

def normalize_draft(obj,owner):
    doc=validate_sections(obj,owner,False)
    doc["sections"]["color"]["document"]=owner.normalize_color(doc["sections"]["color"]["document"])
    return doc

def normalize_saved(obj,owner):
    return validate_sections(obj,owner,True)
