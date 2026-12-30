"""Bounded, non-activating Canvas Form assembly. No render or storage authority."""
import copy
import re
import widget_look_contract as texture
import vector_contour_contract as vector

FORM_DOMAIN="authoring-form"
FORM_LIMIT=48*1024
KIND="hologram-canvas-form"
SHAPE_KEYS=("id","logicalWidth","logicalHeight","centerX","centerY","cornerRadius","chamferCut",
    "lastRadius","lastChamfer","ellipse","polygonSides","lastPolygonSides","starPoints","lastStarPoints",
    "starInner","starCurved","appliedTexture","textureEnabled","positiveLayers","selectedPositiveId",
    "negativeHoles","selectedNegativeId","format")
POS_KEYS=("id","insetX","insetY","opacity","color","contour","radius","cut","sides","starPoints","starInner","starCurved")
NEG_KEYS=("id","kind","centerX","centerY","width","height","radius","cut","polygonSides","starPoints","starInner","starCurved")
FORMAT_BOUNDS={"borderWidth":(0,12),"headerSize":(8,36),"headerInset":(0,36),"headerGap":(0,36),
    "dividerThickness":(1,8),"dividerLength":(10,100),"repeatCount":(2,24),"markSize":(15,90)}

def int_range(v,lo,hi):return type(v) is int and lo<=v<=hi
def hex_color(v):return type(v) is str and re.fullmatch(r"#[0-9a-fA-F]{6}",v) is not None
def identity(v,prefix):
    return type(v) is str and re.fullmatch(re.escape(prefix)+r"-[1-9][0-9]{0,8}",v) is not None
def suffix(v):return int(v.rsplit("-",1)[1])
def boolean(v):return type(v) is bool

def subheader_title(v):
    if (type(v) is not str or not v or re.fullmatch(r"[\s\ufeff]*",v)
            or re.search(r"[\x00-\x1f\x7f-\x9f\u2028\u2029]",v)):
        return False
    try:
        return 1<=len(v.encode("utf-16-le"))//2<=64
    except UnicodeEncodeError:
        return False

def format_record(v,o):
    if v is None:return
    fields=("version","borderSwatchId","borderColor","headerPlacement","dividerVisible",
            "dividerPattern","endpoint","dividerGlow",*FORMAT_BOUNDS)
    v4=type(v) is dict and type(v.get("version")) is int and v.get("version")==4
    v3=type(v) is dict and type(v.get("version")) is int and (v.get("version")==3 or v4 and "subheaders" in v)
    if v3:fields+=("subheaders",)
    if v4:fields+=("verticalDividers",)
    o.require(o.keys(v,*fields)
        and v["version"] in (2,3,4) and type(v["version"]) is int
        and v["headerPlacement"] in ("off","top","bottom")
        and boolean(v["dividerVisible"]) and boolean(v["dividerGlow"])
        and v["dividerPattern"] in ("solid","dash","dot","wave","star","double","zigzag")
        and v["endpoint"] in ("none","diamond","star","cap")
        and all(int_range(v[k],*bounds) for k,bounds in FORMAT_BOUNDS.items())
        and ((v["borderSwatchId"] is None and v["borderColor"] is None)
             or (o.valid_id(v["borderSwatchId"]) and hex_color(v["borderColor"]))),"INVALID_FORM_FORMAT")
    if v4:
        rows=v["verticalDividers"]
        o.require(type(rows) is list and 1<=len(rows)<=6,"INVALID_FORM_VERTICAL_DIVIDERS")
        ids=set()
        bounds={"position":(0,100),"offset":(0,100),"dividerThickness":(1,8),"dividerLength":(10,100),"repeatCount":(2,24),"markSize":(15,90)}
        for row in rows:
            o.require(o.keys(row,"id","dividerPattern","endpoint","dividerGlow","color",*bounds)
                and type(row["id"]) is str and re.fullmatch(r"vertical-[1-6]",row["id"]) and row["id"] not in ids
                and all(int_range(row[k],*b) for k,b in bounds.items())
                and row["dividerPattern"] in ("solid","dash","dot","wave","star","double","zigzag")
                and row["endpoint"] in ("none","diamond","star","cap") and boolean(row["dividerGlow"])
                and (row["color"] is None or hex_color(row["color"])),"INVALID_FORM_VERTICAL_DIVIDERS")
            ids.add(row["id"])
    if not v3:return
    rows=v["subheaders"]
    o.require(type(rows) is list and 1<=len(rows)<=6,"INVALID_FORM_SUBHEADERS")
    ids=set()
    for row in rows:
        o.require(o.keys(row,"id","title","placement","size","gap","divider")
            and type(row["id"]) is str and re.fullmatch(r"subheader-[1-6]",row["id"])
            and row["id"] not in ids and subheader_title(row["title"])
            and row["placement"] in ("top","bottom") and int_range(row["size"],8,28)
            and int_range(row["gap"],0,24) and boolean(row["divider"]),"INVALID_FORM_SUBHEADERS")
        ids.add(row["id"])

def shape(s,o,first):
    imported=type(s) is dict and "vectorContour" in s
    o.require(o.keys(s,*(SHAPE_KEYS+("vectorContour",) if imported else SHAPE_KEYS)) and (s["id"]=="base" if first else identity(s["id"],"shape"))
        and int_range(s["logicalWidth"],80,640) and int_range(s["logicalHeight"],60,420)
        and int_range(s["centerX"],-960,960) and int_range(s["centerY"],-630,630),"INVALID_FORM_SHAPE")
    limit=min(s["logicalWidth"],s["logicalHeight"])//2
    o.require(all(int_range(s[k],0,limit) for k in ("cornerRadius","chamferCut","lastRadius","lastChamfer"))
        and boolean(s["ellipse"]) and (s["polygonSides"]==0 and type(s["polygonSides"]) is int or int_range(s["polygonSides"],3,64))
        and int_range(s["lastPolygonSides"],3,64)
        and (s["starPoints"]==0 and type(s["starPoints"]) is int or int_range(s["starPoints"],3,32))
        and int_range(s["lastStarPoints"],3,32) and int_range(s["starInner"],100,950)
        and boolean(s["starCurved"])
        and sum(bool(s[k]) for k in ("ellipse","polygonSides","starPoints","cornerRadius","chamferCut"))<=1,
        "INVALID_FORM_CONTOUR")
    o.require(boolean(s["textureEnabled"]) and (not s["textureEnabled"] or s["appliedTexture"] is not None),
        "INVALID_FORM_TEXTURE")
    if s["appliedTexture"] is not None:texture.normalize_recipe(s["appliedTexture"],o)
    if imported:
        o.require(vector.validate(s["vectorContour"]) and not any(s[k] for k in ("ellipse","polygonSides","starPoints","cornerRadius","chamferCut"))
            and s["appliedTexture"] is None and not s["textureEnabled"] and not s["positiveLayers"]
            and not s["negativeHoles"] and s["format"] is None, "INVALID_FORM_VECTOR_CONTOUR")
    p=s["positiveLayers"];n=s["negativeHoles"]
    o.require(type(p) is list and len(p)<=6 and type(n) is list and len(n)<=8,"INVALID_FORM_LAYERS")
    for l in p:
        positioned="centerX" in l or "centerY" in l
        keys=POS_KEYS+("centerX","centerY") if positioned else POS_KEYS
        extended=o.keys(l,*keys,"appliedTexture","textureEnabled")
        o.require((o.keys(l,*keys) or extended)
            and (not positioned or int_range(l["centerX"],0,1000) and int_range(l["centerY"],0,1000)) and identity(l["id"],"positive")
            and int_range(l["insetX"],0,450) and int_range(l["insetY"],0,450)
            and int_range(l["opacity"],0,1000) and hex_color(l["color"])
            and l["contour"] in ("inherit","radius","chamfer","ellipse","polygon","star")
            and int_range(l["radius"],0,500) and int_range(l["cut"],0,500)
            and int_range(l["sides"],3,64) and int_range(l["starPoints"],3,32)
            and int_range(l["starInner"],100,950) and boolean(l["starCurved"]),"INVALID_FORM_POSITIVE")
        if extended:
            o.require(boolean(l["textureEnabled"]) and l["appliedTexture"] is not None,"INVALID_FORM_POSITIVE_TEXTURE")
            texture.normalize_recipe(l["appliedTexture"],o)
    for l in n:
        o.require((o.keys(l,*NEG_KEYS) or o.keys(l,*NEG_KEYS,"rotation"))
            and ("rotation" not in l or int_range(l["rotation"],-180,180)) and identity(l["id"],"negative")
            and l["kind"] in ("radius","chamfer","ellipse","polygon","star")
            and int_range(l["centerX"],0,1000) and int_range(l["centerY"],0,1000)
            and int_range(l["width"],25,1000) and int_range(l["height"],25,1000)
            and int_range(l["radius"],0,500) and int_range(l["cut"],0,500)
            and int_range(l["polygonSides"],3,64) and int_range(l["starPoints"],3,32)
            and int_range(l["starInner"],100,950) and boolean(l["starCurved"]),"INVALID_FORM_NEGATIVE")
    pids=[l["id"] for l in p];nids=[l["id"] for l in n]
    o.require(s["selectedPositiveId"] in ["base",*pids]
        and s["selectedNegativeId"] in (nids if nids else [""]),"INVALID_FORM_SELECTION")
    format_record(s["format"],o)
    return pids,nids

def normalize(obj,o,saved=True):
    o.require(o.keys(obj,"kind","version","id","revision","assembly")
        and obj["kind"]==KIND and type(obj["version"]) is int and obj["version"]==1
        and o.valid_id(obj["id"]) and obj["id"]!=o.ORIGINAL
        and o.integer(obj["revision"]) and (not saved or obj["revision"]>0),"INVALID_FORM_DOCUMENT")
    a=obj["assembly"]
    o.require(o.keys(a,"shapes","selectedShapeId","nextShape","nextPositiveLayer","nextNegativeHole","ingredients")
        and type(a["shapes"]) is list and 1<=len(a["shapes"])<=6
        and all(int_range(a[k],1,1000000000) for k in ("nextShape","nextPositiveLayer","nextNegativeHole"))
        and type(a["ingredients"]) is list and len(a["ingredients"])<=16
        and all(o.valid_ref(ref,FORM_DOMAIN) and ref["revision"]>0 for ref in a["ingredients"]),
        "INVALID_FORM_ASSEMBLY")
    allp=[];alln=[]
    for i,s in enumerate(a["shapes"]):
        p,n=shape(s,o,i==0);allp+=p;alln+=n
    ids=[s["id"] for s in a["shapes"]]
    o.require(a["selectedShapeId"] in ids and len(ids)==len(set(ids)) and len(allp)==len(set(allp))
        and len(alln)==len(set(alln)) and len({ref["sha256"] for ref in a["ingredients"]})==len(a["ingredients"])
        and a["nextShape"]>max([suffix(v) for v in ids[1:]]+[0])
        and a["nextPositiveLayer"]>max([suffix(v) for v in allp]+[0])
        and a["nextNegativeHole"]>max([suffix(v) for v in alln]+[0]),"INVALID_FORM_IDENTITIES")
    o.require(sum(len(s["vectorContour"]["commands"]) for s in a["shapes"] if "vectorContour" in s)
              <=vector.MAX_TOTAL_COMMANDS,"INVALID_FORM_VECTOR_SIZE")
    o.require(len(o.encode(obj))<=FORM_LIMIT,"INVALID_FORM_SIZE")
    return copy.deepcopy(obj)
