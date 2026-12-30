"""Exact data-only resolved runtime appearance manifest; never active-eligible."""
import copy
import math
import re

DOMAIN="authoring-loadout"
LIMIT=48*1024
KIND="hologram-live-loadout"
FACTORY_ID="original-post-apollo-loadout"
FACTORY_TITLE="Original Post Apollo"
STARTER_KIND="hologram-composed-loadout"
STARTER_SCOPE="shipped-shared-widget-look-v1"
SCOPE="resolved-shared-appearance-v1"
PALETTE=("red","orange","yellow","green","omnitrix","cyan","blue","purple","magenta","rose","black","dark","white")
TOKENS=("modeCloseSpread","modeCloseActiveOpacity","modeWideSpread","modeWideActiveOpacity",
    "modeHaloHoverStrength","modeHaloSelectedStrength","modeHaloPressedStrength",
    "actionContentGlowRadius","actionContentGlowSamples","actionContentIdleOpacity","actionContentHoverOpacity",
    "actionContentPressedOpacity","actionContentSelectedOpacity","metalCapIdleWashOpacity","metalCapActiveWashOpacity",
    "modeIconIdleOpacity","modeIconHoverOpacity","modeIconPressedOpacity","modeIconSelectedOpacity",
    "modeIconIdleRadius","modeIconHoverRadius","modeIconSelectedRadius","modeIconIdleSamples","modeIconHoverSamples",
    "modeIconSelectedSamples","modeLabelIdleOpacity","modeLabelActiveOpacity","modeLabelPressedOpacity",
    "modeLabelGlowIdleOpacity","modeLabelGlowActiveOpacity","modeLabelGlowRadius","modeLabelGlowSamples",
    "chassisCloseSpread","chassisCloseOpacity","chassisWideSpread","chassisWideOpacity",
    "actionHaloSpread","actionIdleOpacity","actionHoverOpacity","actionSelectedOpacity","actionPressedOpacity",
    "textHashRadius","textHashSamples","textHashOpacity","quietTextOpacity","secondaryTextOpacity")
OMISSIONS=["unregistered-widgets","unmounted-or-unsupported-widget-frames","widget-internal-content-and-custom-paint",
    "non-projector-family-module-appearance","artwork-assets-and-font-files","event-fx-and-animation",
    "wallpaper-and-other-apps","window-placement-and-input-state"]

def num(v,hi=4096):return type(v) in (int,float) and 0<=v<=hi and math.isfinite(v)
def color(v):return type(v) is str and re.fullmatch(r"#[0-9A-F]{6}([0-9A-F]{2})?",v) is not None
def boolean(v):return type(v) is bool
def material(v,o):
    o.require(o.keys(v,"base","edge","highlight","recess","grain")
        and all(color(v[key]) for key in ("base","edge","highlight","recess")),"INVALID_LOADOUT_MATERIAL")
    g=v["grain"]
    o.require(g is None or (o.keys(g,"strength","density","mottle") and all(num(n,1) for n in g.values())),
        "INVALID_LOADOUT_MATERIAL")
def font_name(v):
    return type(v) is str and len(v)<=128 and not any(ord(c)<32 or 127<=ord(c)<=159 or 0xd800<=ord(c)<=0xdfff for c in v)

def frame(v,o):
    o.require(o.keys(v,"variant","fill","border","surface","halo","heading","materialStatus","material","optical")
        and v["variant"] in ("ordinary","projector"),"INVALID_LOADOUT_FRAME")
    f,b,s,h=v["fill"],v["border"],v["surface"],v["halo"]
    o.require(o.keys(f,"color","opacity","visible") and color(f["color"]) and num(f["opacity"],1) and boolean(f["visible"])
        and o.keys(b,"color","width","opacity","visible") and color(b["color"]) and num(b["width"]) and num(b["opacity"],1) and boolean(b["visible"]),
        "INVALID_LOADOUT_PAINT")
    o.require(o.keys(s,"radius","chamferCut","ellipse","polygonSides","starPoints","starInner","starCurved","opacity","clipContent","interiorGlow")
        and all(num(s[k]) for k in ("radius","chamferCut","starInner")) and all(type(s[k]) is int and 0<=s[k]<=64 for k in ("polygonSides","starPoints"))
        and num(s["opacity"],1) and all(boolean(s[k]) for k in ("ellipse","starCurved","clipContent","interiorGlow")),"INVALID_LOADOUT_SURFACE")
    o.require(o.keys(h,"visible","color","closeSpread","closeOpacity","wideSpread","wideOpacity")
        and boolean(h["visible"]) and color(h["color"]) and all(num(h[k]) for k in ("closeSpread","wideSpread"))
        and all(num(h[k],1) for k in ("closeOpacity","wideOpacity")),"INVALID_LOADOUT_HALO")
    heading=v["heading"]
    if heading is not None:
        o.require(o.keys(heading,"kind","color","dividerColor","font") and heading["kind"] in ("managed-default","custom-omitted")
            and color(heading["color"]) and color(heading["dividerColor"]),"INVALID_LOADOUT_HEADING")
        f=heading["font"]
        if heading["kind"]=="custom-omitted":o.require(f is None,"INVALID_LOADOUT_HEADING")
        else:o.require(o.keys(f,"family","resolvedFamily","pixelSize","bold","italic")
            and font_name(f["family"]) and font_name(f["resolvedFamily"]) and num(f["pixelSize"],256)
            and boolean(f["bold"]) and boolean(f["italic"]),"INVALID_LOADOUT_HEADING")
    o.require(v["materialStatus"] in ("captured","none","unsupported"),"INVALID_LOADOUT_MATERIAL")
    if v["materialStatus"]=="captured":material(v["material"],o)
    else:o.require(v["material"] is None,"INVALID_LOADOUT_MATERIAL")
    optical=v["optical"]
    if v["variant"]=="projector":
        o.require(o.keys(optical,"borderColor","borderWidth","outerStrength","innerStrength","innerClip")
            and color(optical["borderColor"]) and num(optical["borderWidth"])
            and all(num(optical[k],32) for k in ("outerStrength","innerStrength")) and boolean(optical["innerClip"]),"INVALID_LOADOUT_OPTICAL")
    else:o.require(optical is None,"INVALID_LOADOUT_OPTICAL")

def dock(v,o):
    o.require(o.keys(v,"kind","artworkInset","beamEnabled","beamRadius","contentGlowEnabled","softGlowEnabled","wideGlowEnabled",
        "perimeterGlowEnabled","rearStrength","frontStrength","rearOpacities","frontOpacities","paint")
        and v["kind"]=="projector-dock" and all(num(v[k]) for k in ("artworkInset","beamRadius","rearStrength","frontStrength"))
        and all(boolean(v[k]) for k in ("beamEnabled","contentGlowEnabled","softGlowEnabled","wideGlowEnabled","perimeterGlowEnabled")),
        "INVALID_LOADOUT_DOCK")
    for k in ("rearOpacities","frontOpacities"):
        a=v[k];o.require(o.keys(a,"idle","hover","press","selected") and all(num(n,1) for n in a.values()),"INVALID_LOADOUT_DOCK")
    o.require(type(v["paint"]) is list and len(v["paint"])==4,"INVALID_LOADOUT_DOCK")
    for row in v["paint"]:
        o.require(o.keys(row,"fill","ink","border","width") and all(color(row[k]) for k in ("fill","ink","border")) and num(row["width"]),"INVALID_LOADOUT_DOCK")

def normalize(v,o,saved=True):
    version=v.get("version") if type(v) is dict else None
    if version==3:return normalize_starter(v,o,saved)
    fields=("kind","version","id","revision","scope","palette","shared","widgets","modules","omissions")
    o.require(type(version) is int and version in (1,2)
        and o.keys(v,*(fields+("derivedFrom",) if version==2 else fields))
        and v["kind"]==KIND and o.valid_id(v["id"]) and v["id"]!=o.ORIGINAL
        and o.integer(v["revision"]) and (not saved or v["revision"]>0) and v["scope"]==SCOPE and v["omissions"]==OMISSIONS,
        "INVALID_LOADOUT_DOCUMENT")
    if version==2:
        o.require(o.valid_ref(v["derivedFrom"],DOMAIN) and v["derivedFrom"]["revision"]>0,"INVALID_LOADOUT_ORIGIN")
    o.require(o.keys(v["palette"],*PALETTE) and all(color(c) for c in v["palette"].values()),"INVALID_LOADOUT_PALETTE")
    shared=v["shared"]
    o.require(o.keys(shared,"tokens","modeHaloColor","joystick","materials") and o.keys(shared["tokens"],*TOKENS)
        and all(num(n,1000) for n in shared["tokens"].values()) and color(shared["modeHaloColor"]) and color(shared["joystick"])
        and o.keys(shared["materials"],"shelf","forestBlack","forestPurple","forestCrt"),"INVALID_LOADOUT_SHARED")
    for m in shared["materials"].values():material(m,o)
    widgets=v["widgets"];modules=v["modules"]
    o.require(type(widgets) is list and 1<=len(widgets)<=48 and type(modules) is list and len(modules)==3,"INVALID_LOADOUT_INVENTORY")
    ids=set()
    for w in widgets:
        o.require(o.keys(w,"id","status","frames") and o.valid_id(w["id"]) and w["id"] not in ids
            and w["status"] in ("captured","not-mounted","unsupported","ambiguous") and type(w["frames"]) is list
            and (1<=len(w["frames"])<=4 if w["status"]=="captured" else not w["frames"]),"INVALID_LOADOUT_INVENTORY")
        ids.add(w["id"])
        for f in w["frames"]:frame(f,o)
    ids=set()
    for m in modules:
        o.require(o.keys(m,"id","status","recipe") and m["id"] in ("projector","creation-station","music-creation-station")
            and m["id"] not in ids and m["status"] in ("captured","not-mounted","unsupported"),"INVALID_LOADOUT_MODULE")
        ids.add(m["id"])
        if m["status"]=="captured":dock(m["recipe"],o)
        else:o.require(m["recipe"] is None,"INVALID_LOADOUT_MODULE")
    o.require(len(o.encode(v))<=LIMIT,"INVALID_LOADOUT_SIZE")
    return v


def validate_derivation(draft,source,source_ref,o):
    """The v2 authoring seam admits shared palette, exact target heading
    and explicitly supported frame paint/halo fields only."""
    o.require(draft["version"]==2 and draft["derivedFrom"]==source_ref,"INVALID_LOADOUT_ORIGIN")
    test=copy.deepcopy(draft);test.pop("derivedFrom")
    original=editable_source(source);original.pop("derivedFrom",None)
    test["id"]=original["id"];test["revision"]=original["revision"];test["version"]=original["version"]
    test["palette"]=original["palette"]
    o.require(len(test["widgets"])==len(original["widgets"]),"LOADOUT_TARGETS_CHANGED")
    for n,(w,prior) in enumerate(zip(test["widgets"],original["widgets"])):
        o.require(w["id"]==prior["id"] and len(w["frames"])==len(prior["frames"]),"LOADOUT_TARGETS_CHANGED")
        for f,base in zip(w["frames"],prior["frames"]):
            # Exact allowlisted sections of the same frame; all material,
            # heading exceptions, target identity and other records remain.
            allowed={"fill":("color","opacity"),"border":("color","opacity","width"),
                "surface":("radius",),"halo":("color","closeSpread","closeOpacity","wideSpread","wideOpacity"),
                "optical":("borderColor","borderWidth","outerStrength","innerStrength")}
            for section,fields in allowed.items():
                if f[section] is None or base[section] is None:continue
                if section=="surface" and (base[section]["chamferCut"] or base[section]["ellipse"] or base[section]["polygonSides"] or base[section]["starPoints"]):
                    continue
                for field in fields:f[section][field]=base[section][field]
            h,b=f["heading"],base["heading"]
            if h and b and h["kind"]==b["kind"]=="managed-default":
                h["font"]=b["font"];h["color"]=b["color"]
    o.require(test==original,"UNSUPPORTED_LOADOUT_EDIT")


def apply_edit(source,ref,edit,o):
    """Rebuild from immutable owner bytes, never a UI copy of untouched fields."""
    o.require((o.keys(edit,"palette","headings") or o.keys(edit,"palette","headings","frames")) and o.keys(edit["palette"],*PALETTE)
        and all(color(c) for c in edit["palette"].values()) and type(edit["headings"]) is list
        and len(edit["headings"])<=192,"INVALID_LOADOUT_EDIT")
    draft=editable_source(source);draft["version"]=2;draft["derivedFrom"]=ref;draft["palette"]=edit["palette"]
    seen=set()
    for item in edit["headings"]:
        o.require(o.keys(item,"widgetId","frameIndex","font","color") and o.valid_id(item["widgetId"])
            and type(item["frameIndex"]) is int and item["frameIndex"]>=0,"INVALID_LOADOUT_TARGET")
        key=(item["widgetId"],item["frameIndex"])
        w=next((w for w in draft["widgets"] if w["id"]==key[0]),None)
        o.require(key not in seen and w is not None and key[1]<len(w["frames"]),"INVALID_LOADOUT_TARGET")
        seen.add(key)
        h=w["frames"][key[1]]["heading"]
        o.require(h is not None and h["kind"]=="managed-default","INVALID_LOADOUT_TARGET")
        h["font"]=item["font"];h["color"]=item["color"]
    frames=edit.get("frames",[])
    o.require(type(frames) is list and len(frames)<=192,"INVALID_LOADOUT_EDIT")
    seen=set()
    for item in frames:
        o.require(o.keys(item,"widgetId","frameIndex","sections") and o.valid_id(item["widgetId"])
            and type(item["frameIndex"]) is int and item["frameIndex"]>=0,"INVALID_LOADOUT_TARGET")
        key=(item["widgetId"],item["frameIndex"])
        w=next((w for w in draft["widgets"] if w["id"]==key[0]),None)
        o.require(key not in seen and w is not None and key[1]<len(w["frames"]),"INVALID_LOADOUT_TARGET")
        seen.add(key)
        f=w["frames"][key[1]]
        allowed=("fill","border","surface","halo","optical")
        changes=item["sections"]
        o.require(type(changes) is dict and changes and all(k in allowed for k in changes),"UNSUPPORTED_LOADOUT_EDIT")
        for k,v in changes.items():f[k]=v
    return normalize(draft,o,False)


def factory_document(o):
    # The actual existing shared Widget Look root is the factory source.
    # Preview dimensions and glow demo use its established editor defaults;
    # they are not desktop window geometry or a captured runtime inventory.
    shared=o.look_contract.root(o)
    shared["id"]="creation-station-look-draft"
    shared["parent"]=o.look_contract.parent(o)
    palette=o.seed_palette(2);palette["id"]="loadout-palette-draft"
    shared["sections"]["color"]={"kind":"unsaved-color-draft","document":palette}
    shared["sections"]["canvas"].update(previewWidth=320,previewHeight=180)
    shared["sections"]["fonts"]["previewGlow"]={"strengthPercent":100,"colorRole":"default"}
    return {"kind":STARTER_KIND,"version":3,"id":FACTORY_ID,"revision":0,"scope":STARTER_SCOPE,
        "derivedFrom":None,"sharedLook":o.look_contract.normalize_draft(shared,o)}

def factory_ref(o):return o.reference(DOMAIN,factory_document(o))

def factory_entry(o):
    return {"id":FACTORY_ID,"name":FACTORY_TITLE,"kind":"loadout","ref":factory_ref(o),
        "selectable":True,"activeEligible":False,"bundled":True,"scope":STARTER_SCOPE}

def normalize_starter(v,o,saved):
    o.require(o.keys(v,"kind","version","id","revision","scope","derivedFrom","sharedLook")
        and v["kind"]==STARTER_KIND and v["version"]==3 and v["scope"]==STARTER_SCOPE
        and o.valid_id(v["id"]) and v["id"]!=o.ORIGINAL and o.integer(v["revision"]),"INVALID_LOADOUT_STARTER")
    if v["id"]==FACTORY_ID:
        o.require(v==factory_document(o),"IMMUTABLE_FACTORY")
        return v
    o.require((not saved or v["revision"]>0) and o.valid_ref(v["derivedFrom"],DOMAIN)
        and v["derivedFrom"]["version"]==3,"INVALID_LOADOUT_ORIGIN")
    out=copy.deepcopy(v);out["sharedLook"]=o.look_contract.normalize_draft(v["sharedLook"],o)
    o.require(len(o.encode(out))<=LIMIT,"INVALID_LOADOUT_SIZE")
    return out

def starter_edit(source,ref,shared,o):
    o.require(source["version"]==3,"INVALID_LOADOUT_ORIGIN")
    return normalize_starter({"kind":STARTER_KIND,"version":3,"id":"loadout-starter-draft","revision":0,
        "scope":STARTER_SCOPE,"derivedFrom":ref,"sharedLook":shared},o,False)


def editable_source(source):
    doc=copy.deepcopy(source)
    if doc["version"]==4:
        doc.pop("bundledSource")
        doc["kind"]=KIND;doc["version"]=1
    return doc
