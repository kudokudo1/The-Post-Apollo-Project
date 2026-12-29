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

MAX_PACKAGE=16*1024
MAX_STATE=256*1024
MAX_REQUEST=64*1024
MAX_PROFILES=64
MAX_REVISIONS=256
MAX_INT=2**53-1
ORIGINAL="original-post-apollo"
DOMAINS=("colors","appearance")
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


def normalize(domain,obj):
    require(domain in DOMAINS,"UNSUPPORTED_PROFILE_DOMAIN")
    return normalize_color(obj) if domain=="colors" else normalize_appearance(obj)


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
    return [ref for domain in DOMAINS for history in state["profiles"][domain].values() for ref in history]


def get_package(root,state,ref):
    require(valid_ref(ref),"INVALID_REFERENCE")
    domain=ref["domain"]
    if ref["id"]==ORIGINAL:
        doc=seed_palette(ref["version"]) if domain=="colors" else original_appearance()
        require(reference(domain,doc)==ref,"UNKNOWN_ORIGINAL_REFERENCE")
        return doc
    history=state["profiles"][domain].get(ref["id"],[])
    require(ref in history,"UNKNOWN_REFERENCE")
    with package_directory(root,domain,ref["id"]) as folder:
        raw=read(folder,package_name(ref),MAX_PACKAGE)
    require(digest(raw)==ref["sha256"],"PACKAGE_DIGEST_MISMATCH")
    doc=normalize(domain,parse(raw,MAX_PACKAGE))
    require(encode(doc)==raw and reference(domain,doc)==ref,"PACKAGE_INTEGRITY_FAILED")
    return doc


def validate_state(root,raw):
    state=parse(raw,MAX_STATE)
    require(keys(state,"format","generation","profiles","activeAppearance","previousAppearance") and
            type(state["format"]) is int and state["format"]==1 and integer(state["generation"]) and
            keys(state["profiles"],*DOMAINS),"INVALID_STATE")
    count=0
    for domain in DOMAINS:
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
    for ref in refs(state):
        doc=get_package(root,state,ref)
        if ref["domain"]=="appearance":
            get_package(root,state,doc["sections"]["color"])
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


def initialize(root):
    with owner(root,True) as fd:
        require(read(fd,"state.json",MAX_STATE,optional=True) is None,"OWNER_ALREADY_INITIALIZED")
        # Never admit an existing unknown filesystem or silently restore an
        # absent state over previously populated packages.
        require(set(os.listdir(fd))=={"owner.lock"},"ROOT_NOT_EMPTY")
        for domain in DOMAINS:
            with package_directory(fd,domain,create=True):
                pass
        state={"format":1,"generation":0,"profiles":{domain:{} for domain in DOMAINS},
               "activeAppearance":reference("appearance",original_appearance()),"previousAppearance":None}
        return state_write(fd,state,None)


def publish(root,state,raw,request):
    require(keys(request,"operation","domain","id","expectedRevision","draft",
                 "expectedGeneration","expectedStateSha256"),"INVALID_REQUEST")
    cas(state,raw,request)
    domain,ident=request["domain"],request["id"]
    require(domain in DOMAINS,"UNSUPPORTED_PROFILE_DOMAIN")
    require(valid_id(ident) and ident!=ORIGINAL,"INVALID_ID")
    # Imported/pure draft identity is not durable identity: an explicit new
    # target can adopt content from any validated color or appearance draft.
    draft=normalize(domain,request["draft"])
    history=state["profiles"][domain].get(ident,[])
    expected=request["expectedRevision"]
    require((not history and expected is None) or
            (history and integer(expected,1) and expected==len(history)),"STALE_PROFILE")
    if history:
        require(draft["id"]==ident,"DRAFT_ID_MISMATCH")
        old=get_package(root,state,history[-1])
        comparable={**draft,"revision":old["revision"]}
        require(comparable!=old,"NO_CHANGE")
    else:
        require(len(state["profiles"][domain])<MAX_PROFILES,"PROFILE_CAPACITY")
    require(len(refs(state))<MAX_REVISIONS,"REVISION_CAPACITY")
    doc={**draft,"id":ident,"revision":len(history)+1}
    if domain=="appearance":
        get_package(root,state,doc["sections"]["color"])
    payload=encode(doc)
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
    state["profiles"][domain][ident]=history+[ref]
    state["generation"]+=1
    return {**state_write(root,state,raw),"published":ref}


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
        if op=="resolve":
            require(keys(request,"operation"),"INVALID_REQUEST")
            return resolve(root,state,state["activeAppearance"])
        if op=="preview":
            require(keys(request,"operation","domain","draft"),"INVALID_REQUEST")
            doc=normalize(request["domain"],request["draft"])
            if request["domain"]=="appearance":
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
