#!/usr/bin/env python3
"""H2b explicit disposable local profile owner; no live application adapter.

The editor-independent JSON operation protocol owns color and minimal
appearance package revisions plus the active appearance reference. No
runtime path, credentials, executable assets, application reload or UI.
"""
import argparse
from contextlib import contextmanager, ExitStack
import fcntl
import hashlib
import json
import os
from pathlib import Path
import re
import secrets
import stat
import sys
import widget_look_contract as look_contract
import canvas_form_contract as form_contract
import loadout_contract
import material_asset_contract
import typography_preset_contract
import animation_asset_contract
import effect_asset_contract
import bundled_loadout_contract as factory_catalog
import unicodedata

MAX_PACKAGE=16*1024
MAX_STATE=256*1024
MAX_REQUEST=64*1024
MAX_PROFILES=64
MAX_REVISIONS=256
MAX_INT=2**53-1
ORIGINAL="original-post-apollo"
BASE_DOMAINS=("colors","appearance")
AUTHORING_DOMAIN="authoring-colors"
LEGACY_DOMAINS=BASE_DOMAINS+(AUTHORING_DOMAIN,)
LOOK_DOMAIN=look_contract.LOOK_DOMAIN
LOOK_DOMAINS=LEGACY_DOMAINS+(LOOK_DOMAIN,)
FORM_DOMAIN=form_contract.FORM_DOMAIN
FORM_DOMAINS=LOOK_DOMAINS+(FORM_DOMAIN,)
LOADOUT_DOMAIN=loadout_contract.DOMAIN
LOADOUT_DOMAINS=FORM_DOMAINS+(LOADOUT_DOMAIN,)
ASSET_CONTRACTS={material_asset_contract.DOMAIN:material_asset_contract,
                 typography_preset_contract.DOMAIN:typography_preset_contract,
                 animation_asset_contract.DOMAIN:animation_asset_contract,
                 effect_asset_contract.DOMAIN:effect_asset_contract}
DOMAINS=LOADOUT_DOMAINS+tuple(ASSET_CONTRACTS)
SEEDS=Path(__file__).resolve().parents[2]/"services/hologram"


class Rejected(ValueError):
    pass


def require(ok, reason):
    if not ok:
        raise Rejected(reason)


def encode(obj):
    return json.dumps(obj,ensure_ascii=False,sort_keys=True,separators=(",",":"),allow_nan=False).encode("utf-8")


def digest(raw):
    return hashlib.sha256(raw).hexdigest()


def pairs(items):
    result={}
    for k,v in items:
        require(k not in result,"DUPLICATE_JSON_KEY")
        result[k]=v
    return result


def parse(raw,limit):
    require(type(raw) is bytes and 0<len(raw)<=limit,"INVALID_JSON_SIZE")
    def bad_constant(_):
        raise Rejected("INVALID_JSON_CONSTANT")
    try:
        return json.loads(raw.decode("utf-8"),object_pairs_hook=pairs,parse_constant=bad_constant)
    except Rejected:
        raise
    except (UnicodeError,ValueError,RecursionError) as e:
        raise Rejected("INVALID_JSON") from e


def keys(obj,*names):
    return type(obj) is dict and set(obj)==set(names)


def integer(n,minimum=0):
    return type(n) is int and minimum<=n<=MAX_INT


def valid_id(ident):
    return type(ident) is str and re.fullmatch(r"[a-z][a-z0-9-]{0,63}",ident) is not None


def sha(value):
    return type(value) is str and re.fullmatch(r"[0-9a-f]{64}",value) is not None


def normalize_color(obj):
    # H2a PalettePolicy.js remains the canonical policy. Derive the exact
    # versioned names from its immutable seed and verify parity in tests.
    require(keys(obj,"version","id","revision","palette"),"INVALID_DOCUMENT")
    require(type(obj["version"]) is int and obj["version"] in (1,2),"UNSUPPORTED_VERSION")
    require(valid_id(obj["id"]),"INVALID_ID")
    require(integer(obj["revision"]),"INVALID_REVISION")
    seed=seed_palette(obj["version"])
    palette=obj["palette"]
    require(type(palette) is dict and set(palette)==set(seed["palette"]),"INVALID_PALETTE_KEYS")
    require(all(type(v) is str and re.fullmatch(r"#[0-9a-fA-F]{6}",v) for v in palette.values()),"INVALID_COLOR")
    return {**obj,"palette":{name:palette[name].upper() for name in seed["palette"]}}


def seed_palette(version):
    require(type(version) is int and version in (1,2),"UNSUPPORTED_VERSION")
    path=SEEDS/("OriginalPaletteV1.json" if version==1 else "OriginalPalette.json")
    seed=parse(path.read_bytes(),MAX_PACKAGE)
    require(keys(seed,"version","id","revision","palette") and
            seed["version"]==version and seed["id"]==ORIGINAL and seed["revision"]==0,
            "INVALID_ORIGINAL_SEED")
    return seed


def reference(domain,doc):
    return {"domain":domain,"id":doc["id"],"version":doc["version"],
            "revision":doc["revision"],"sha256":digest(encode(doc))}


def valid_ref(ref,domain=None):
    return (keys(ref,"domain","id","version","revision","sha256") and
            ref["domain"] in DOMAINS and (domain is None or ref["domain"]==domain) and
            valid_id(ref["id"]) and integer(ref["version"],1) and integer(ref["revision"]) and sha(ref["sha256"]))


def original_appearance():
    # Minimal built-in appearance reference, not a full Original Post Apollo
    # capture. v1's color seed remains separately addressable.
    return {"version":1,"id":ORIGINAL,"revision":0,
            "sections":{"color":reference("colors",seed_palette(2))}}


def normalize_appearance(obj):
    require(keys(obj,"version","id","revision","sections"),"INVALID_APPEARANCE")
    require(type(obj["version"]) is int and obj["version"]==1,"UNSUPPORTED_VERSION")
    require(valid_id(obj["id"]),"INVALID_ID")
    require(integer(obj["revision"]),"INVALID_REVISION")
    require(keys(obj["sections"],"color"),"UNSUPPORTED_APPEARANCE_SECTION")
    require(valid_ref(obj["sections"]["color"],"colors"),"INVALID_COLOR_REFERENCE")
    return obj


def authoring_text(value,limit, multiline=False):
    return (type(value) is str and 0<len(value)<=limit
            and not any(0xD800<=ord(c)<=0xDFFF or ord(c)==127
                        or (ord(c)<32 and not (multiline and c in "\n\r\t"))
                        for c in value))


def valid_display_name(value):
    return (authoring_text(value,96) and bool(value.strip())
            and not any(unicodedata.category(c)=="Cc" or c in "\u2028\u2029" for c in value))


def display_name(state,ref):
    return state.get("displayNames",{}).get(ref["sha256"],ref["id"])


def display_key(value):
    return unicodedata.normalize("NFKC",value).strip().casefold()


def current_named_refs(state):
    return [history[-1] for domain in ("colors",AUTHORING_DOMAIN)
            for ident,history in state["profiles"].get(domain,{}).items()
            if not (domain=="colors" and look_contract.internal_palette_id(ident))]

def current_look_refs(state):
    return [history[-1] for history in state["profiles"].get(LOOK_DOMAIN,{}).values()]


def current_form_refs(state):
    return [history[-1] for history in state["profiles"].get(FORM_DOMAIN,{}).values()]


def current_asset_refs(state,domain):
    require(domain in ASSET_CONTRACTS,"UNSUPPORTED_PROFILE_DOMAIN")
    return [history[-1] for history in state["profiles"].get(domain,{}).values()]

def current_loadout_refs(state):
    return [history[-1] for history in state["profiles"].get(LOADOUT_DOMAIN,{}).values()]


def normalize_authoring(obj):
    """Lossless authoring record, deliberately never a color eligibility ref."""
    require(keys(obj,"version","id","revision","semanticDraft","source","swatches","nextCustomSwatch"),
            "INVALID_AUTHORING_DOCUMENT")
    require(type(obj["version"]) is int and obj["version"]==1 and valid_id(obj["id"])
            and integer(obj["revision"]),"INVALID_AUTHORING_DOCUMENT")
    semantic=normalize_color(obj["semanticDraft"])
    require(semantic["version"]==2,"UNSUPPORTED_VERSION")
    source=obj["source"]
    require(keys(source,"kind","name","receipt") and source["kind"] in ("original","user","bundled","picture")
            and authoring_text(source["name"],128),"INVALID_AUTHORING_SOURCE")
    receipt=source["receipt"]
    kind=source["kind"]
    if kind=="original":
        require(receipt is None,"INVALID_AUTHORING_SOURCE")
    elif kind=="user":
        require(valid_ref(receipt,"colors") and receipt["id"]==semantic["id"],"INVALID_AUTHORING_SOURCE")
    elif kind=="bundled":
        require(keys(receipt,"catalogId","catalogSha256","entrySha256","provenance")
                and valid_id(receipt["catalogId"]) and sha(receipt["catalogSha256"])
                and sha(receipt["entrySha256"]) and type(receipt["provenance"]) is list
                and 1<=len(receipt["provenance"])<=4,"INVALID_AUTHORING_SOURCE")
        for row in receipt["provenance"]:
            require(keys(row,"repository","commit","path","sourceSha256","notice","sourceUrl","license",
                         "noticeSha256","noticeText") and
                    all(authoring_text(row[key],512) for key in ("repository","path","notice","sourceUrl"))
                    and type(row["commit"]) is str and re.fullmatch(r"[0-9a-f]{40}",row["commit"])
                    and sha(row["sourceSha256"]) and sha(row["noticeSha256"])
                    and row["license"]=="MIT" and authoring_text(row["noticeText"],8192,True)
                    and digest(row["noticeText"].encode("utf-8"))==row["noticeSha256"],
                    "INVALID_AUTHORING_PROVENANCE")
    else:
        require(source["name"]=="Local Picture","INVALID_PICTURE_RECEIPT")
        validate_picture_receipt(receipt)
    rows=obj["swatches"]
    require(type(rows) is list and len(rows)<=128 and (len(rows)>0 or kind in ("original","user")),
            "INVALID_AUTHORING_SWATCHES")
    identities=set()
    max_custom=0
    normalized=[]
    for row in rows:
        require((keys(row,"id","hex") or keys(row,"id","hex","label") or keys(row,"id","hex","label","origin"))
                and type(row["id"]) is str and re.fullmatch(r"(?:source-[0-9]{1,3}|picture-s[0-9]{2}|custom-[1-9][0-9]{0,14})",row["id"])
                and row["id"] not in identities and type(row["hex"]) is str
                and re.fullmatch(r"#[0-9A-F]{6}",row["hex"])
                and ("label" not in row or authoring_text(row["label"],128)),"INVALID_AUTHORING_SWATCHES")
        identities.add(row["id"])
        if row["id"].startswith("source-"):
            require(kind=="bundled" and "label" in row,"INVALID_AUTHORING_SWATCHES")
        elif row["id"].startswith("picture-"):
            require(kind=="picture" and "label" in row,"INVALID_AUTHORING_SWATCHES")
        if "origin" in row:
            require(row["id"].startswith("custom-"),"INVALID_SWATCH_ORIGIN")
            validate_swatch_origin(row["origin"])
        if row["id"].startswith("custom-"):
            max_custom=max(max_custom,int(row["id"][7:]))
        normalized.append(row)
    require(integer(obj["nextCustomSwatch"],1) and max_custom<obj["nextCustomSwatch"]<=2**31-1,
            "INVALID_SWATCH_SEQUENCE")
    normalized_doc={**obj,"semanticDraft":semantic,"swatches":normalized}
    require(len(encode(normalized_doc))<=MAX_PACKAGE,"INVALID_PACKAGE_SIZE")
    return normalized_doc


def validate_swatch_origin(origin):
    """Optional exact source identity for an appended custom swatch; v1 remains readable."""
    fields=("kind","swatchId","hex")
    require(type(origin) is dict and origin.get("kind") in ("original","user","authoring","bundled")
            and authoring_text(origin.get("swatchId"),64) and type(origin.get("hex")) is str
            and re.fullmatch(r"#[0-9A-F]{6}",origin["hex"]),"INVALID_SWATCH_ORIGIN")
    kind=origin["kind"]
    if kind=="original":
        require(keys(origin,*fields),"INVALID_SWATCH_ORIGIN")
    elif kind=="bundled":
        require(keys(origin,*fields,"catalogId","catalogSha256","entrySha256")
                and valid_id(origin["catalogId"]) and sha(origin["catalogSha256"])
                and sha(origin["entrySha256"]) and re.fullmatch(r"source-[0-9]{1,3}",origin["swatchId"]),
                "INVALID_SWATCH_ORIGIN")
    else:
        require(keys(origin,*fields,"ref") and valid_ref(origin["ref"],"colors" if kind=="user" else AUTHORING_DOMAIN),
                "INVALID_SWATCH_ORIGIN")


def verify_added_sources(root,state,doc,previous=None):
    prior={row["id"]:row.get("origin") for row in (previous or {}).get("swatches",[])}
    catalog_reads={}
    for row in doc["swatches"]:
        origin=row.get("origin")
        if row["id"] in prior:
            require(prior[row["id"]]==origin,"SWATCH_ORIGIN_CHANGED")
            continue  # exact historical receipt, not reinterpreted
        if origin is None:continue
        kind,ident=origin["kind"],origin["swatchId"]
        if kind=="original":
            actual=seed_palette(2)["palette"].get(ident)
        elif kind=="bundled":
            entry=origin["catalogId"]
            if entry not in catalog_reads:
                # Import lazily: the catalog reader itself imports this owner.
                import theme_catalog_candidate as theme_catalog
                try:catalog_reads[entry]=theme_catalog.run({"operation":"inspect","id":entry})
                except (ValueError,OSError,KeyError,TypeError) as exc:raise Rejected("SWATCH_SOURCE_CHANGED") from exc
            selected=catalog_reads[entry]
            require(selected["catalogSha256"]==origin["catalogSha256"] and selected["entrySha256"]==origin["entrySha256"],"SWATCH_SOURCE_CHANGED")
            values=list(selected["entry"]["swatches"].values())
            index=int(ident[7:]);actual=values[index] if index<len(values) else None
        else:
            source=get_package(root,state,origin["ref"])
            actual=source["palette"].get(ident) if kind=="user" else next((s["hex"] for s in source["swatches"] if s["id"]==ident),source["semanticDraft"]["palette"].get(ident))
        require(type(actual) is str and actual.upper()==origin["hex"],"SWATCH_SOURCE_CHANGED")


def validate_picture_receipt(receipt):
    # Exact digest-associated source receipt from the picture editor. It
    # deliberately contains neither path nor image bytes.
    require(keys(receipt,"kind","source","generator","previewSha256")
            and receipt["kind"]=="hologram-picture-color-source-v1"
            and sha(receipt["previewSha256"])
            and keys(receipt["generator"],"id","version","decoder","decoderVersion")
            and receipt["generator"]["id"]=="local-rgb-histogram" and type(receipt["generator"]["version"]) is int
            and receipt["generator"]["version"]==1 and receipt["generator"]["decoder"]=="Pillow"
            and authoring_text(receipt["generator"]["decoderVersion"],64),"INVALID_PICTURE_RECEIPT")
    source=receipt["source"]
    require(keys(source,"imageSha256","format","width","height","sampleWidth","sampleHeight","visibleSamples")
            and sha(source["imageSha256"]) and source["format"] in ("PNG","JPEG","WEBP")
            and all(integer(source[key],1) for key in ("width","height","sampleWidth","sampleHeight","visibleSamples"))
            and source["width"]<=8192 and source["height"]<=8192
            and source["width"]*source["height"]<=16_000_000
            and source["sampleWidth"]==min(source["width"],96)
            and source["sampleHeight"]==min(source["height"],96)
            and source["visibleSamples"]<=source["sampleWidth"]*source["sampleHeight"],
            "INVALID_PICTURE_RECEIPT")

def normalize(domain,obj):
    require(domain in DOMAINS,"UNSUPPORTED_PROFILE_DOMAIN")
    if domain=="colors":return normalize_color(obj)
    if domain=="appearance":return normalize_appearance(obj)
    if domain==LOOK_DOMAIN:return look_contract.normalize_saved(obj,sys.modules[__name__])
    if domain==FORM_DOMAIN:return form_contract.normalize(obj,sys.modules[__name__])
    if domain==LOADOUT_DOMAIN:return loadout_contract.normalize(obj,sys.modules[__name__])
    if domain in ASSET_CONTRACTS:return ASSET_CONTRACTS[domain].normalize(obj,sys.modules[__name__])
    return normalize_authoring(obj)


# All owned paths are descriptor-relative and built from fixed names or
# validated identities. A caller supplies a pre-created private fixture root.
def directory(parent,name,create=False,private=True):
    if create:
        try:
            os.mkdir(name,mode=0o700,dir_fd=parent)
            os.fsync(parent)
        except FileExistsError:
            pass
    descriptor=os.open(name,os.O_RDONLY|os.O_DIRECTORY|os.O_NOFOLLOW,dir_fd=parent)
    try:
        st=os.fstat(descriptor)
        require(stat.S_ISDIR(st.st_mode) and
                (not private or (st.st_uid==os.getuid() and st.st_mode&0o077==0)),
                "UNSAFE_DIRECTORY")
    except BaseException:
        os.close(descriptor)
        raise
    return descriptor


@contextmanager
def root_directory(path):
    require(type(path) is str and path.startswith("/") and
            path==os.path.normpath(path) and path!="/","INVALID_ROOT")
    with ExitStack() as stack:
        fd=os.open("/",os.O_RDONLY|os.O_DIRECTORY)
        stack.callback(os.close,fd)
        parts=Path(path).parts[1:]
        for i,part in enumerate(parts):
            fd=directory(fd,part,private=i==len(parts)-1)
            stack.callback(os.close,fd)
        yield fd


def regular(fd):
    st=os.fstat(fd)
    require(stat.S_ISREG(st.st_mode) and st.st_uid==os.getuid() and
            st.st_nlink==1 and st.st_mode&0o177==0,"UNSAFE_FILE")
    return st


def read(parent,name,limit,optional=False):
    try:
        fd=os.open(name,os.O_RDONLY|os.O_NOFOLLOW|os.O_NONBLOCK,dir_fd=parent)
    except FileNotFoundError:
        if optional:
            return None
        raise Rejected("MISSING_PACKAGE") from None
    with os.fdopen(fd,"rb") as inp:
        before=regular(inp.fileno())
        require(before.st_size<=limit,"INVALID_FILE_SIZE")
        raw=inp.read(limit+1)
        after=regular(inp.fileno())
        require(len(raw)==before.st_size and len(raw)<=limit and
                (before.st_size,before.st_mtime_ns,before.st_ctime_ns)==
                (after.st_size,after.st_mtime_ns,after.st_ctime_ns),"FILE_CHANGED")
        return raw


def atomic(parent,name,raw,expected,limit):
    require(len(raw)<=limit,"INVALID_FILE_SIZE")
    temporary=".pending-"+secrets.token_hex(16)
    fd=os.open(temporary,os.O_WRONLY|os.O_CREAT|os.O_EXCL|os.O_NOFOLLOW,
               0o600,dir_fd=parent)
    try:
        with os.fdopen(fd,"wb") as out:
            out.write(raw)
            out.flush()
            os.fsync(out.fileno())
        require(read(parent,name,limit,optional=True)==expected,"FILE_CHANGED")
        os.replace(temporary,name,src_dir_fd=parent,dst_dir_fd=parent)
        try:
            os.fsync(parent)
        except OSError as exc:
            # The replacement may already be visible; never report a clean
            # refusal or retry automatically after the uncertain boundary.
            raise Rejected("OUTCOME_UNKNOWN_READ_STATE") from exc
    finally:
        try:
            os.unlink(temporary,dir_fd=parent)
        except FileNotFoundError:
            pass


@contextmanager
def owner(root,initialize=False):
    with root_directory(root) as directory_fd:
        flags=os.O_RDWR|os.O_NOFOLLOW|os.O_NONBLOCK
        if initialize:
            flags|=os.O_CREAT
        try:
            lock=os.open("owner.lock",flags,0o600,dir_fd=directory_fd)
        except FileNotFoundError:
            raise Rejected("OWNER_NOT_INITIALIZED") from None
        try:
            regular(lock)
            try:
                fcntl.flock(lock,fcntl.LOCK_EX|fcntl.LOCK_NB)
            except BlockingIOError:
                raise Rejected("OWNER_BUSY") from None
            yield directory_fd
        finally:
            os.close(lock)


@contextmanager
def package_directory(root,domain,ident=None,create=False):
    require(domain in DOMAINS,"UNSUPPORTED_PROFILE_DOMAIN")
    with ExitStack() as stack:
        fd=directory(root,"profiles",create)
        stack.callback(os.close,fd)
        fd=directory(fd,domain,create)
        stack.callback(os.close,fd)
        if ident is not None:
            require(valid_id(ident) and ident!=ORIGINAL,"INVALID_ID")
            fd=directory(fd,ident,create)
            stack.callback(os.close,fd)
        yield fd


def package_name(ref):
    return str(ref["revision"])+"-"+ref["sha256"]+".json"


def refs(state):
    return [ref for domain in state["profiles"] for history in state["profiles"][domain].values() for ref in history]


def get_package(root,state,ref):
    require(valid_ref(ref),"INVALID_REFERENCE")
    domain=ref["domain"]
    if factory_catalog.builtin_ref(ref,sys.modules[__name__]):
        return factory_catalog.resolve(ref,sys.modules[__name__])["document"]
    if ref["id"]==ORIGINAL:
        require(domain in BASE_DOMAINS,"UNKNOWN_ORIGINAL_REFERENCE")
        doc=seed_palette(ref["version"]) if domain=="colors" else original_appearance()
        require(reference(domain,doc)==ref,"UNKNOWN_ORIGINAL_REFERENCE")
        return doc
    history=state["profiles"].get(domain,{}).get(ref["id"],[])
    require(ref in history,"UNKNOWN_REFERENCE")
    with package_directory(root,domain,ref["id"]) as folder:
        limit=form_contract.FORM_LIMIT if domain==FORM_DOMAIN else loadout_contract.LIMIT if domain==LOADOUT_DOMAIN else MAX_PACKAGE
        raw=read(folder,package_name(ref),limit)
    require(digest(raw)==ref["sha256"],"PACKAGE_DIGEST_MISMATCH")
    doc=normalize(domain,parse(raw,limit))
    require(encode(doc)==raw and reference(domain,doc)==ref,"PACKAGE_INTEGRITY_FAILED")
    return doc


def validate_state(root,raw):
    state=parse(raw,MAX_STATE)
    require(type(state) is dict and type(state.get("format")) is int and state["format"] in (1,2,3,4,5,6,7),"INVALID_STATE")
    fields=("format","generation","profiles","activeAppearance","previousAppearance")
    require(keys(state,*(fields+("displayNames",) if state["format"]>=3 else fields))
            and integer(state["generation"]) and
            keys(state["profiles"],*(BASE_DOMAINS if state["format"]==1 else LEGACY_DOMAINS if state["format"]<=3 else LOOK_DOMAINS if state["format"]==4 else FORM_DOMAINS if state["format"]==5 else LOADOUT_DOMAINS if state["format"]==6 else LOADOUT_DOMAINS+tuple(d for d in ASSET_CONTRACTS if d in state["profiles"])))
            and (state["format"]!=7 or any(d in state["profiles"] for d in ASSET_CONTRACTS)),"INVALID_STATE")
    count=0
    for domain in state["profiles"]:
        catalog=state["profiles"][domain]
        require(type(catalog) is dict and len(catalog)<=MAX_PROFILES,"INVALID_CATALOG")
        for ident,history in catalog.items():
            require(valid_id(ident) and ident!=ORIGINAL and type(history) is list and history,
                    "INVALID_CATALOG")
            for i,ref in enumerate(history,1):
                require(valid_ref(ref,domain) and ref["id"]==ident and ref["revision"]==i,
                        "INVALID_CATALOG")
            count+=len(history)
    require(count<=MAX_REVISIONS and encode(state)==raw,"INVALID_STATE")
    if state["format"]>=3:
        titles=state["displayNames"]
        eligible={ref["sha256"] for ref in refs(state) if ref["domain"] in ("colors",AUTHORING_DOMAIN,LOOK_DOMAIN,FORM_DOMAIN,LOADOUT_DOMAIN,*ASSET_CONTRACTS)}
        require(type(titles) is dict and set(titles)<=eligible
                and all(valid_display_name(name) for name in titles.values()),"INVALID_DISPLAY_NAMES")
    for ref in refs(state):
        doc=get_package(root,state,ref)
        if ref["domain"] in ("appearance",LOOK_DOMAIN):
            get_package(root,state,doc["sections"]["color"])
        elif ref["domain"]==AUTHORING_DOMAIN:
            if doc["source"]["kind"]=="user":get_package(root,state,doc["source"]["receipt"])
            for row in doc["swatches"]:
                origin=row.get("origin")
                if origin and origin["kind"] in ("user","authoring"):
                    require(origin["ref"]!=ref,"INVALID_SWATCH_SELF_REFERENCE")
                    get_package(root,state,origin["ref"])
        elif ref["domain"] in ASSET_CONTRACTS:
            for ingredient in getattr(ASSET_CONTRACTS[ref["domain"]],"references",lambda _:[])(doc):
                require(ingredient!=ref,"INVALID_ASSET_SELF_REFERENCE")
                get_package(root,state,ingredient)
        elif ref["domain"]==FORM_DOMAIN:
            for ingredient in doc["assembly"]["ingredients"]:
                require(ingredient!=ref,"INVALID_FORM_SELF_REFERENCE")
                get_package(root,state,ingredient)
    for slot in ("activeAppearance","previousAppearance"):
        ref=state[slot]
        if slot=="previousAppearance" and ref is None:
            continue
        require(valid_ref(ref,"appearance"),"INVALID_ACTIVE_REFERENCE")
        doc=get_package(root,state,ref)
        get_package(root,state,doc["sections"]["color"])
    return state


def state_read(root):
    raw=read(root,"state.json",MAX_STATE)
    return validate_state(root,raw),raw


def report(state,raw):
    return {"state":state,"stateSha256":digest(raw)}


def state_write(root,state,before):
    raw=encode(state)
    validate_state(root,raw)
    atomic(root,"state.json",raw,before,MAX_STATE)
    return report(state,raw)


def cas(state,raw,request):
    require(integer(request["expectedGeneration"]) and sha(request["expectedStateSha256"]) and
            request["expectedGeneration"]==state["generation"] and
            request["expectedStateSha256"]==digest(raw),"STALE_STATE")
    require(state["generation"]<MAX_INT,"GENERATION_EXHAUSTED")


def empty_bootstrap_layout(fd):
    """Only the exact pre-state mkdir prefix from initialize, while locked.

    No state, package, pending atomic file, unknown entry, symlink or
    unowned/writable directory may be silently recovered. Do not delete
    anything; the existing immutable store remains the sole authority.
    """
    entries=set(os.listdir(fd))
    if entries=={"owner.lock"}:
        return True
    if entries!={"owner.lock","profiles"}:
        return False
    with ExitStack() as stack:
        profiles_fd=directory(fd,"profiles")
        stack.callback(os.close,profiles_fd)
        domains=set(os.listdir(profiles_fd))
        if not domains.issubset(BASE_DOMAINS):
            return False
        for domain in domains:
            domain_fd=directory(profiles_fd,domain)
            stack.callback(os.close,domain_fd)
            if os.listdir(domain_fd):
                return False
        return True


def initialization_pending(root):
    """Read-only classification under the existing lock, no creation."""
    try:
        with owner(root) as fd:
            return empty_bootstrap_layout(fd)
    except Rejected as exc:
        if str(exc)=="OWNER_NOT_INITIALIZED":
            return False
        raise


def initialize(root):
    with owner(root,True) as fd:
        require(read(fd,"state.json",MAX_STATE,optional=True) is None,"OWNER_ALREADY_INITIALIZED")
        # Never admit an existing unknown filesystem or silently restore an
        # absent state over previously populated packages.
        require(empty_bootstrap_layout(fd),"ROOT_NOT_EMPTY")
        for domain in BASE_DOMAINS:
            with package_directory(fd,domain,create=True):
                pass
        state={"format":1,"generation":0,"profiles":{domain:{} for domain in BASE_DOMAINS},
               "activeAppearance":reference("appearance",original_appearance()),"previousAppearance":None}
        return state_write(fd,state,None)


def publish(root,state,raw,request):
    fields=("operation","domain","id","expectedRevision","draft","expectedGeneration","expectedStateSha256")
    require(keys(request,*fields) or keys(request,*fields,"displayName"),"INVALID_REQUEST")
    cas(state,raw,request)
    domain,ident=request["domain"],request["id"]
    require(domain in LEGACY_DOMAINS,"UNSUPPORTED_PROFILE_DOMAIN")
    require(not (domain=="colors" and look_contract.internal_palette_id(ident)),"RESERVED_LOOK_PALETTE")
    require(valid_id(ident) and ident!=ORIGINAL,"INVALID_ID")
    # Imported/pure draft identity is not durable identity: an explicit new
    # target can adopt content from any validated color or appearance draft.
    draft=normalize(domain,request["draft"])
    if domain in ("colors",AUTHORING_DOMAIN):
        other=AUTHORING_DOMAIN if domain=="colors" else "colors"
        require(ident not in state["profiles"].get(other,{}),"PRESET_EXISTS")
    history=state["profiles"].get(domain,{}).get(ident,[])
    title=request.get("displayName")
    if "displayName" in request:
        require(domain in ("colors",AUTHORING_DOMAIN) and valid_display_name(title),"INVALID_DISPLAY_NAME")
        require(all(ref["id"]==ident and ref["domain"]==domain or display_key(display_name(state,ref))!=display_key(title)
                    for ref in current_named_refs(state)),"PRESET_NAME_EXISTS")
    elif history and history[-1]["sha256"] in state.get("displayNames",{}):
        title=display_name(state,history[-1])
    expected=request["expectedRevision"]
    require((not history and expected is None) or
            (history and integer(expected,1) and expected==len(history)),"STALE_PROFILE")
    if history:
        require(draft["id"]==ident,"DRAFT_ID_MISMATCH")
        old=get_package(root,state,history[-1])
        comparable={**draft,"revision":old["revision"]}
        require(comparable!=old or (title is not None and title!=display_name(state,history[-1])),"NO_CHANGE")
    else:
        require(len(state["profiles"].get(domain,{}))<MAX_PROFILES,"PROFILE_CAPACITY")
    require(len(refs(state))<MAX_REVISIONS,"REVISION_CAPACITY")
    doc={**draft,"id":ident,"revision":len(history)+1}
    if domain=="appearance":
        require(not look_contract.internal_palette_id(doc["sections"]["color"]["id"]),"LOOK_PALETTE_NOT_ACTIVE_ELIGIBLE")
        get_package(root,state,doc["sections"]["color"])
    elif domain==AUTHORING_DOMAIN:
        if doc["source"]["kind"]=="user":get_package(root,state,doc["source"]["receipt"])
        verify_added_sources(root,state,doc,old if history else None)
    payload=encode(doc)
    require(len(payload)<=MAX_PACKAGE,"INVALID_PACKAGE_SIZE")
    ref=reference(domain,doc)
    with package_directory(root,domain,ident,create=True) as folder:
        name=package_name(ref)
        existing=read(folder,name,MAX_PACKAGE,optional=True)
        if existing is None:
            atomic(folder,name,payload,None,MAX_PACKAGE)
        else:
            # Recover only the exact deterministic unpublished payload;
            # it is not a catalog admission until the state CAS commits.
            require(existing==payload,"PACKAGE_INTEGRITY_FAILED")
    if domain==AUTHORING_DOMAIN and state["format"]==1:
        state["format"]=2
        state["profiles"][domain]={}
    state["profiles"][domain][ident]=history+[ref]
    if title is not None:
        if state["format"]<3:
            state["format"]=3
            state["profiles"].setdefault(AUTHORING_DOMAIN,{})
            state["displayNames"]={}
        state["displayNames"][ref["sha256"]]=title
    state["generation"]+=1
    return {**state_write(root,state,raw),"published":ref}


def write_look_blob(root,domain,doc):
    payload=encode(doc)
    require(len(payload)<=MAX_PACKAGE,"INVALID_PACKAGE_SIZE")
    ref=reference(domain,doc)
    with package_directory(root,domain,doc["id"],create=True) as folder:
        name=package_name(ref)
        existing=read(folder,name,MAX_PACKAGE,optional=True)
        if existing is None:
            atomic(folder,name,payload,None,MAX_PACKAGE)
        else:
            require(existing==payload,"PACKAGE_INTEGRITY_FAILED")
    return ref


def publish_look(root,state,raw,request):
    """Publish immutable color (if needed) and composed authoring look under
    one owner lock and a single state CAS. Never changes active appearance."""
    require(keys(request,"operation","id","displayName","sourceRef","draft",
                 "expectedGeneration","expectedStateSha256"),"INVALID_REQUEST")
    cas(state,raw,request)
    ident,title,source=request["id"],request["displayName"],request["sourceRef"]
    require(valid_id(ident) and ident not in (ORIGINAL,look_contract.ROOT)
        and not look_contract.internal_palette_id(ident),"INVALID_ID")
    require(valid_display_name(title),"INVALID_DISPLAY_NAME")
    draft=look_contract.normalize_draft(request["draft"],sys.modules[__name__])
    looks=state["profiles"].get(LOOK_DOMAIN,{})
    history=looks.get(ident,[])
    prior=None
    if source is not None:
        require(valid_ref(source,LOOK_DOMAIN),"INVALID_SOURCE_REFERENCE")
        source_history=looks.get(source["id"],[])
        require(source_history and source_history[-1]==source,"STALE_SOURCE")
        prior=get_package(root,state,source)
    if history:
        require(source==history[-1],"PRESET_EXISTS")
    else:
        require(len(looks)<MAX_PROFILES,"PROFILE_CAPACITY")
    require(all(ref["id"]==ident and ref["domain"]==LOOK_DOMAIN or
        display_key(display_name(state,ref))!=display_key(title) for ref in current_look_refs(state)),
        "PRESET_NAME_EXISTS")

    palette=draft["sections"]["color"]["document"]
    original=seed_palette(2)
    color_doc=None
    color_history=[]
    if palette["palette"]==original["palette"]:
        color_ref=reference("colors",original)
    elif prior is not None and get_package(root,state,prior["sections"]["color"])["palette"]==palette["palette"]:
        color_ref=prior["sections"]["color"]
    else:
        color_id=look_contract.PALETTE_PREFIX+digest(ident.encode("utf-8"))[:32]
        color_history=state["profiles"]["colors"].get(color_id,[])
        # An old unrelated reserved-name collision cannot be adopted.
        if color_history:
            require(bool(history) and any(get_package(root,state,old)["sections"]["color"]["id"]==color_id
                for old in history),"LOOK_PALETTE_ID_COLLISION")
        else:
            require(len(state["profiles"]["colors"])<MAX_PROFILES,"PROFILE_CAPACITY")
        color_doc={**palette,"id":color_id,"revision":len(color_history)+1}
        color_ref=reference("colors",color_doc)
    doc={**draft,"id":ident,"revision":len(history)+1}
    doc["sections"]["color"]=color_ref
    doc=look_contract.normalize_saved(doc,sys.modules[__name__])
    if history:
        old=get_package(root,state,history[-1])
        require({**doc,"revision":old["revision"]}!=old or title!=display_name(state,history[-1]),"NO_CHANGE")
    require(len(refs(state))+1+int(color_doc is not None)<=MAX_REVISIONS,"REVISION_CAPACITY")
    require(len(encode(doc))<=MAX_PACKAGE and (color_doc is None or len(encode(color_doc))<=MAX_PACKAGE),
            "INVALID_PACKAGE_SIZE")

    # Write immutable blobs only after validation. If interruption occurs
    # before state replacement, neither is catalog-admitted. No retry.
    if color_doc is not None:
        require(write_look_blob(root,"colors",color_doc)==color_ref,"PACKAGE_INTEGRITY_FAILED")
    ref=write_look_blob(root,LOOK_DOMAIN,doc)
    state["format"]=max(4,state["format"])
    state["profiles"].setdefault(AUTHORING_DOMAIN,{})
    state["profiles"].setdefault(LOOK_DOMAIN,{})
    state.setdefault("displayNames",{})
    if color_doc is not None:
        state["profiles"]["colors"][color_doc["id"]]=color_history+[color_ref]
    state["profiles"][LOOK_DOMAIN][ident]=history+[ref]
    state["displayNames"][ref["sha256"]]=title
    state["generation"]+=1
    return {**state_write(root,state,raw),"published":ref,"colorRef":color_ref}



def publish_form(root,state,raw,request):
    """One immutable non-active assembly, one existing owner lock and state CAS."""
    require(keys(request,"operation","id","displayName","sourceRef","draft",
                 "expectedGeneration","expectedStateSha256"),"INVALID_REQUEST")
    cas(state,raw,request)
    ident,title,source=request["id"],request["displayName"],request["sourceRef"]
    require(valid_id(ident) and ident!=ORIGINAL and valid_display_name(title),"INVALID_FORM_NAME")
    draft=form_contract.normalize(request["draft"],sys.modules[__name__],False)
    forms=state["profiles"].get(FORM_DOMAIN,{})
    history=forms.get(ident,[])
    if source is not None:
        require(valid_ref(source,FORM_DOMAIN),"INVALID_SOURCE_REFERENCE")
        old=forms.get(source["id"],[])
        require(old and old[-1]==source,"STALE_SOURCE")
        get_package(root,state,source)
    if history:require(source==history[-1],"PRESET_EXISTS")
    else:require(len(forms)<MAX_PROFILES,"PROFILE_CAPACITY")
    require(all(ref["id"]==ident or display_key(display_name(state,ref))!=display_key(title)
        for ref in current_form_refs(state)),"PRESET_NAME_EXISTS")
    for ingredient in draft["assembly"]["ingredients"]:get_package(root,state,ingredient)
    doc=form_contract.normalize({**draft,"id":ident,"revision":len(history)+1},sys.modules[__name__])
    if history:
        old=get_package(root,state,history[-1])
        require({**doc,"revision":old["revision"]}!=old or title!=display_name(state,history[-1]),"NO_CHANGE")
    require(len(refs(state))<MAX_REVISIONS,"REVISION_CAPACITY")
    payload=encode(doc)
    ref=reference(FORM_DOMAIN,doc)
    with package_directory(root,FORM_DOMAIN,ident,create=True) as folder:
        name=package_name(ref)
        existing=read(folder,name,form_contract.FORM_LIMIT,optional=True)
        if existing is None:atomic(folder,name,payload,None,form_contract.FORM_LIMIT)
        else:require(existing==payload,"PACKAGE_INTEGRITY_FAILED")
    state["format"]=max(5,state["format"])
    state["profiles"].setdefault(AUTHORING_DOMAIN,{})
    state["profiles"].setdefault(LOOK_DOMAIN,{})
    state["profiles"].setdefault(FORM_DOMAIN,{})
    state.setdefault("displayNames",{})
    state["profiles"][FORM_DOMAIN][ident]=history+[ref]
    state["displayNames"][ref["sha256"]]=title
    state["generation"]+=1
    return {**state_write(root,state,raw),"published":ref}

def publish_loadout(root,state,raw,request):
    require(keys(request,"operation","id","displayName","sourceRef","draft","expectedGeneration","expectedStateSha256"),"INVALID_REQUEST")
    cas(state,raw,request)
    ident,title,source=request["id"],request["displayName"],request["sourceRef"]
    require(valid_id(ident) and ident!=ORIGINAL and valid_display_name(title),"INVALID_LOADOUT_NAME")
    draft=loadout_contract.normalize(request["draft"],sys.modules[__name__],False)
    loads=state["profiles"].get(LOADOUT_DOMAIN,{})
    history=loads.get(ident,[])
    require(not factory_catalog.reserved_id(ident,sys.modules[__name__]) or bool(history),"IMMUTABLE_FACTORY")
    if source is not None:
        require(valid_ref(source,LOADOUT_DOMAIN),"INVALID_SOURCE_REFERENCE")
        old=loads.get(source["id"],[])
        builtin=factory_catalog.builtin_ref(source,sys.modules[__name__])
        require(builtin or (old and old[-1]==source),"STALE_SOURCE")
        if builtin:
            row=factory_catalog.resolve(source,sys.modules[__name__])
            require(display_key(title)!=display_key(row["name"]),"IMMUTABLE_FACTORY")
        prior=get_package(root,state,source)
        if draft["version"]==1:require(prior["version"] in (1,2),"INVALID_LOADOUT_ORIGIN")
        if draft["version"]==2:require(prior["version"] in (1,2,4),"INVALID_LOADOUT_ORIGIN")
        if draft["version"]==2:loadout_contract.validate_derivation(draft,prior,source,sys.modules[__name__])
        if draft["version"]==3:
            require(prior["version"]==3 and draft["derivedFrom"]==source,"INVALID_LOADOUT_ORIGIN")
    else:require(draft["version"]==1,"INVALID_LOADOUT_ORIGIN")
    if history:require(source==history[-1],"PRESET_EXISTS")
    else:
        require(display_key(title)!=display_key(loadout_contract.FACTORY_TITLE),"IMMUTABLE_FACTORY")
        require(len(loads)<MAX_PROFILES,"PROFILE_CAPACITY")
    require(all(ref["id"]==ident or display_key(display_name(state,ref))!=display_key(title)
        for ref in current_loadout_refs(state)),"PRESET_NAME_EXISTS")
    doc=loadout_contract.normalize({**draft,"id":ident,"revision":len(history)+1},sys.modules[__name__])
    if history:
        old=get_package(root,state,history[-1])
        require({**doc,"revision":old["revision"]}!=old or title!=display_name(state,history[-1]),"NO_CHANGE")
    require(len(refs(state))<MAX_REVISIONS,"REVISION_CAPACITY")
    payload=encode(doc);ref=reference(LOADOUT_DOMAIN,doc)
    with package_directory(root,LOADOUT_DOMAIN,ident,create=True) as folder:
        name=package_name(ref);existing=read(folder,name,loadout_contract.LIMIT,optional=True)
        if existing is None:atomic(folder,name,payload,None,loadout_contract.LIMIT)
        else:require(existing==payload,"PACKAGE_INTEGRITY_FAILED")
    state["format"]=max(6,state["format"])
    for domain in LOADOUT_DOMAINS:state["profiles"].setdefault(domain,{})
    state.setdefault("displayNames",{})
    state["profiles"][LOADOUT_DOMAIN][ident]=history+[ref]
    state["displayNames"][ref["sha256"]]=title
    state["generation"]+=1
    return {**state_write(root,state,raw),"published":ref}


def publish_asset(root,state,raw,request):
    """Generic typed authored assets, immutable revisions, no active slot."""
    require(keys(request,"operation","domain","id","displayName","sourceRef","draft","expectedGeneration","expectedStateSha256"),"INVALID_REQUEST")
    cas(state,raw,request)
    domain,ident,title,source=request["domain"],request["id"],request["displayName"],request["sourceRef"]
    require(type(domain) is str and domain in ASSET_CONTRACTS,"UNSUPPORTED_PROFILE_DOMAIN")
    contract=ASSET_CONTRACTS[domain]
    require(valid_id(ident) and ident!=ORIGINAL and valid_display_name(title),"INVALID_ASSET_NAME")
    require(not getattr(contract,"reserved_id",lambda _:False)(ident)
        and not getattr(contract,"reserved_name",lambda *_:False)(title,sys.modules[__name__]),"IMMUTABLE_FACTORY")
    draft=contract.normalize(request["draft"],sys.modules[__name__],False)
    assets=state["profiles"].get(domain,{})
    history=assets.get(ident,[])
    if source is not None:
        require(valid_ref(source,domain),"INVALID_SOURCE_REFERENCE")
        prior=assets.get(source["id"],[])
        require(prior and prior[-1]==source,"STALE_SOURCE")
        get_package(root,state,source)
    if history:require(source==history[-1],"PRESET_EXISTS")
    else:require(len(assets)<MAX_PROFILES,"PROFILE_CAPACITY")
    require(all(ref["id"]==ident or display_key(display_name(state,ref))!=display_key(title)
        for ref in current_asset_refs(state,domain)),"PRESET_NAME_EXISTS")
    for ingredient in getattr(contract,"references",lambda _:[])(draft):get_package(root,state,ingredient)
    doc=contract.normalize({**draft,"id":ident,"revision":len(history)+1},sys.modules[__name__])
    if history:
        old=get_package(root,state,history[-1])
        require({**doc,"revision":old["revision"]}!=old or title!=display_name(state,history[-1]),"NO_CHANGE")
    require(len(refs(state))<MAX_REVISIONS,"REVISION_CAPACITY")
    payload=encode(doc);require(len(payload)<=MAX_PACKAGE,"PACKAGE_TOO_LARGE");ref=reference(domain,doc)
    with package_directory(root,domain,ident,create=True) as folder:
        name=package_name(ref);existing=read(folder,name,MAX_PACKAGE,optional=True)
        if existing is None:atomic(folder,name,payload,None,MAX_PACKAGE)
        else:require(existing==payload,"PACKAGE_INTEGRITY_FAILED")
    state["format"]=7
    for key in LOADOUT_DOMAINS:state["profiles"].setdefault(key,{})
    state["profiles"].setdefault(domain,{})
    state.setdefault("displayNames",{})
    state["profiles"][domain][ident]=history+[ref]
    state["displayNames"][ref["sha256"]]=title
    state["generation"]+=1
    return {**state_write(root,state,raw),"published":ref}


def resolve_look(root,state,ref):
    require(valid_ref(ref,LOOK_DOMAIN),"INVALID_LOOK_REFERENCE")
    doc=get_package(root,state,ref)
    color_ref=doc["sections"]["color"]
    return {"ref":ref,"document":doc,"colorRef":color_ref,
            "palette":get_package(root,state,color_ref)}


def resolve(root,state,appearance_ref):
    require(valid_ref(appearance_ref,"appearance"),"INVALID_APPEARANCE_REFERENCE")
    appearance=get_package(root,state,appearance_ref)
    color_ref=appearance["sections"]["color"]
    return {"appearance":appearance,"appearanceRef":appearance_ref,
            "colorRef":color_ref,"palette":get_package(root,state,color_ref)}


def run(path,request):
    require(type(request) is dict and type(request.get("operation")) is str,"INVALID_REQUEST")
    op=request["operation"]
    if op=="initialize":
        require(keys(request,"operation"),"INVALID_REQUEST")
        return initialize(path)
    with owner(path) as root:
        state,raw=state_read(root)
        if op=="state":
            require(keys(request,"operation"),"INVALID_REQUEST")
            return {**report(state,raw),"original":[reference("colors",seed_palette(1)),
                reference("colors",seed_palette(2)),reference("appearance",original_appearance())]}
        if op=="open":
            require(keys(request,"operation","ref"),"INVALID_REQUEST")
            return {"ref":request["ref"],"document":get_package(root,state,request["ref"])}
        if op=="resolve-look":
            require(keys(request,"operation","ref"),"INVALID_REQUEST")
            return resolve_look(root,state,request["ref"])
        if op=="publish-look":
            return publish_look(root,state,raw,request)
        if op=="publish-asset":
            return publish_asset(root,state,raw,request)
        if op=="publish-form":
            return publish_form(root,state,raw,request)
        if op=="publish-loadout":
            return publish_loadout(root,state,raw,request)
        if op=="resolve":
            require(keys(request,"operation"),"INVALID_REQUEST")
            return resolve(root,state,state["activeAppearance"])
        if op=="preview":
            require(keys(request,"operation","domain","draft"),"INVALID_REQUEST")
            doc=normalize(request["domain"],request["draft"])
            if request["domain"] in ("appearance",LOOK_DOMAIN):
                get_package(root,state,doc["sections"]["color"])
            return {"draft":doc,"stateSha256":digest(raw)}
        if op=="publish":
            return publish(root,state,raw,request)
        if op in ("select","rollback"):
            fields=("operation","expectedGeneration","expectedStateSha256")
            require(keys(request,*(fields+("ref",) if op=="select" else fields)),"INVALID_REQUEST")
            cas(state,raw,request)
            target=request["ref"] if op=="select" else state["previousAppearance"]
            require(target is not None,"NO_ROLLBACK_TARGET")
            resolve(root,state,target)
            if target==state["activeAppearance"]:
                return {**report(state,raw),"changed":False}
            state["previousAppearance"],state["activeAppearance"]=state["activeAppearance"],target
            state["generation"]+=1
            return {**state_write(root,state,raw),"changed":True}
        raise Rejected("UNKNOWN_OPERATION")


def cli():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--fixture-root",required=True)
    args=parser.parse_args()
    try:
        request=parse(sys.stdin.buffer.read(MAX_REQUEST+1),MAX_REQUEST)
        result=run(args.fixture_root,request)
        print(json.dumps({"ok":True,**result},ensure_ascii=False,allow_nan=False))
    except (Rejected,OSError,TypeError,KeyError) as exc:
        # Do not expose filesystem paths/contents. Refusals before replacement
        # preserve state. A post-replacement durability failure is UNKNOWN
        # and needs an independent readback, never an automatic retry.
        reason=str(exc) if isinstance(exc,Rejected) else "UNSAFE_OR_UNAVAILABLE_STORAGE"
        print(json.dumps({"ok":False,"reason":reason}))
        return 2
    return 0


if __name__=="__main__":
    raise SystemExit(cli())
