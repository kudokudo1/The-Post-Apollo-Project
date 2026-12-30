"""Read-only reviewed rich Loadout packages, never consumer-write authority."""
import copy
from pathlib import Path

CATALOG=Path(__file__).resolve().parents[2]/"services/hologram/loadouts"
MAX_CATALOG=32*1024
MAX_PACKAGE=64*1024
MAX_ENTRIES=32
PREFIX="factory-loadout-"
# Exact registered widget identities in shell.qml and AppControlShellMount.
PORTABLE_TARGETS=frozenset(("appcontrol","camera","hospital","finance","git","company","tasks","forest","hub","cpu",
    "weather","social","time","notifications","tomograph","projector","creation-station","music-creation-station","shelf"))


def reserved_id(ident,o):
    return type(ident) is str and (ident==o.loadout_contract.FACTORY_ID or ident.startswith(PREFIX))


def builtin_ref(ref,o):
    return type(ref) is dict and ref.get("domain")==o.LOADOUT_DOMAIN and (
        ref.get("version")==4 and reserved_id(ref.get("id"),o)
        or ref.get("id")==o.loadout_contract.FACTORY_ID and ref.get("version")==3 and ref.get("revision")==0)


def read_bounded(path,limit,o):
    o.require(path.is_file() and not path.is_symlink(),"BUNDLED_LOADOUT_FILE_UNAVAILABLE")
    with path.open("rb") as f:raw=f.read(limit+1)
    o.require(0<len(raw)<=limit,"BUNDLED_LOADOUT_FILE_SIZE")
    return raw


def fonts_in(doc):
    names=set()
    for w in doc["widgets"]:
        for f in w["frames"]:
            h=f["heading"]
            if h is not None and h["font"] is not None:
                names.update(v for v in (h["font"]["family"],h["font"]["resolvedFamily"]) if v)
    return sorted(names)


def validate_export(export,o):
    o.require(o.keys(export,"kind","version","sourceRef","sourceDocument","reviewRequired","coverage","activeEligible")
        and export["kind"]=="hologram-factory-review-candidate" and type(export["version"]) is int and export["version"]==1
        and export["reviewRequired"] is True and export["activeEligible"] is False,"INVALID_FACTORY_EXPORT")
    ref=export["sourceRef"];doc=export["sourceDocument"]
    o.require(o.valid_ref(ref,o.LOADOUT_DOMAIN) and ref["version"] in (1,2) and ref["revision"]>0,"INVALID_FACTORY_SOURCE")
    normalized=o.loadout_contract.normalize(doc,o)
    o.require(normalized==doc and o.reference(o.LOADOUT_DOMAIN,doc)==ref and export["coverage"]==doc["scope"],"FACTORY_SOURCE_DIGEST_MISMATCH")
    o.require(all(w["id"] in PORTABLE_TARGETS for w in doc["widgets"]),"UNREVIEWED_WIDGET_ID")
    return doc


def prepare(export,ident,name,revision,approved_fonts,public_review,o):
    doc=validate_export(export,o)
    o.require(public_review is True,"PUBLIC_APPEARANCE_REVIEW_REQUIRED")
    o.require(reserved_id(ident,o) and o.valid_id(ident) and o.valid_display_name(name)
        and type(revision) is int and 1<=revision<=2147483647,"INVALID_FACTORY_IDENTITY")
    if ident==o.loadout_contract.FACTORY_ID:
        o.require(name==o.loadout_contract.FACTORY_TITLE,"INVALID_FACTORY_IDENTITY")
    else:
        o.require(o.display_key(name)!=o.display_key(o.loadout_contract.FACTORY_TITLE),"INVALID_FACTORY_IDENTITY")
    o.require(type(approved_fonts) is list and all(type(f) is str for f in approved_fonts)
        and len(approved_fonts)==len(set(approved_fonts)) and sorted(approved_fonts)==fonts_in(doc),
        "PORTABLE_FONT_REVIEW_REQUIRED")
    package={"kind":"hologram-reviewed-bundled-loadout","version":1,"id":ident,"name":name,"revision":revision,
        "review":{"audience":"public-repository","appearanceReviewed":True,"portableFonts":sorted(approved_fonts),
                  "targetIds":sorted(w["id"] for w in doc["widgets"])},
        "source":copy.deepcopy(export)}
    o.require(len(o.encode(package))<=MAX_PACKAGE,"BUNDLED_LOADOUT_FILE_SIZE")
    return package


def validate_package(package,o):
    o.require(o.keys(package,"kind","version","id","name","revision","review","source")
        and package["kind"]=="hologram-reviewed-bundled-loadout" and type(package["version"]) is int and package["version"]==1
        and o.keys(package["review"],"audience","appearanceReviewed","portableFonts","targetIds")
        and package["review"]["audience"]=="public-repository","INVALID_FACTORY_PACKAGE")
    tested=prepare(package["source"],package["id"],package["name"],package["revision"],
        package["review"]["portableFonts"],package["review"]["appearanceReviewed"],o)
    o.require(package==tested,"INVALID_FACTORY_REVIEW")
    return package


def document(package,o):
    package=validate_package(package,o)
    doc=copy.deepcopy(package["source"]["sourceDocument"])
    lineage=doc.pop("derivedFrom",None)
    doc.update(kind="hologram-bundled-loadout",version=4,id=package["id"],revision=package["revision"],
        bundledSource={"sourceRef":package["source"]["sourceRef"],"sourceParentRef":lineage,
            "packageSha256":o.digest(o.encode(package)),"review":package["review"]})
    return doc


def entry(package,o):
    return {"id":package["id"],"name":package["name"],"kind":"loadout","ref":o.reference(o.LOADOUT_DOMAIN,document(package,o)),
        "selectable":True,"activeEligible":False,"bundled":True,"scope":package["source"]["coverage"]}


def load_catalog(o):
    # Existing releases without the new optional catalog retain the original
    # starter. A present but corrupt catalog is never silently substituted.
    o.require(not CATALOG.is_symlink(),"BUNDLED_LOADOUT_CATALOG_UNAVAILABLE")
    if not CATALOG.exists():return {"version":1,"defaultId":o.loadout_contract.FACTORY_ID,"entries":[]},[]
    o.require(CATALOG.is_dir(),"BUNDLED_LOADOUT_CATALOG_UNAVAILABLE")
    raw=read_bounded(CATALOG/"catalog-v1.json",MAX_CATALOG,o)
    catalog=o.parse(raw,MAX_CATALOG)
    o.require(o.keys(catalog,"version","defaultId","entries") and type(catalog["version"]) is int and catalog["version"]==1
        and reserved_id(catalog["defaultId"],o) and type(catalog["entries"]) is list and len(catalog["entries"])<=MAX_ENTRIES,
        "INVALID_BUNDLED_LOADOUT_CATALOG")
    packages=[];seen=set();names={}
    for e in catalog["entries"]:
        o.require(o.keys(e,"id","revision","file","sha256") and reserved_id(e["id"],o) and o.valid_id(e["id"])
            and type(e["revision"]) is int and e["revision"]>0 and o.sha(e["sha256"])
            and e["file"]==e["id"]+"-r"+str(e["revision"])+".json","INVALID_BUNDLED_LOADOUT_ENTRY")
        key=(e["id"],e["revision"]);o.require(key not in seen,"DUPLICATE_FACTORY_REVISION");seen.add(key)
        payload=read_bounded(CATALOG/e["file"],MAX_PACKAGE,o)
        o.require(o.digest(payload)==e["sha256"],"BUNDLED_LOADOUT_DIGEST_MISMATCH")
        p=validate_package(o.parse(payload,MAX_PACKAGE),o)
        o.require(p["id"]==e["id"] and p["revision"]==e["revision"],"BUNDLED_LOADOUT_ID_MISMATCH")
        name=o.display_key(p["name"])
        o.require(name not in names or names[name]==p["id"],"DUPLICATE_FACTORY_NAME");names[name]=p["id"]
        packages.append(p)
    o.require(catalog["defaultId"]==o.loadout_contract.FACTORY_ID or any(p["id"]==catalog["defaultId"] for p in packages),
        "UNKNOWN_FACTORY_DEFAULT")
    return catalog,packages


def entries(o):
    catalog,packages=load_catalog(o)
    rows={o.loadout_contract.FACTORY_ID:o.loadout_contract.factory_entry(o)}
    for p in sorted(packages,key=lambda p:p["revision"]):rows[p["id"]]=entry(p,o)
    return [dict(row,default=(ident==catalog["defaultId"])) for ident,row in sorted(rows.items(),key=lambda pair:(pair[0]!=catalog["defaultId"],pair[0]))]


def resolve(ref,o):
    if ref.get("version")==3 and ref.get("id")==o.loadout_contract.FACTORY_ID:
        o.require(ref==o.loadout_contract.factory_ref(o),"UNKNOWN_ORIGINAL_REFERENCE")
        return {**o.loadout_contract.factory_entry(o),"document":o.loadout_contract.factory_document(o)}
    _,packages=load_catalog(o)
    for p in packages:
        row=entry(p,o)
        if row["ref"]==ref:return {**row,"document":document(p,o)}
    raise o.Rejected("UNKNOWN_ORIGINAL_REFERENCE")
