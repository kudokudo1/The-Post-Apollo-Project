#!/usr/bin/env python3
"""Local Creation Station color archive adapter. No theme activation.

The fixed application data path is derived from the process environment,
never from a UI request. The existing profile owner is the sole writer.
"""
import os
import stat
import re
import unicodedata
from pathlib import Path
import sys
from contextlib import ExitStack
import creation_catalog_read as catalog
import profile_store_candidate as owner

def verify_home_ancestry(root_fd,user_component,system_uid,user_uid):
    """Verify canonical target through descriptors; no link is followed."""
    if user_component in ("",".","..") or "/" in user_component:
        return False
    try:
        with ExitStack() as stack:
            fd=root_fd
            for name,expected in (("var",system_uid),("home",system_uid),(user_component,user_uid)):
                fd=owner.directory(fd,name,private=False)
                stack.callback(os.close,fd)
                info=os.fstat(fd)
                if info.st_uid!=expected or info.st_mode&0o022:
                    return False
            return True
    except (owner.Rejected,OSError):
        return False


def trusted_system_home(user_component):
    fd=os.open("/",os.O_RDONLY|os.O_DIRECTORY|os.O_NOFOLLOW)
    try:
        root=os.fstat(fd)
        return (root.st_uid==0 and not root.st_mode&0o022
                and verify_home_ancestry(fd,user_component,0,os.getuid()))
    finally:
        os.close(fd)


def canonical_system_home_alias(base):
    """Fedora Atomic's conventional /home -> /var/home system alias.

    This recognizes exactly the root-owned symlink at /home beneath the
    protected filesystem root. It does not resolve any user-provided path,
    per-user symlink, alternative target, or component below /var/home.
    The canonical path still passes the original descriptor no-follow walk.
    """
    if not base.startswith("/home/"):
        return base
    try:
        root=os.lstat("/")
        alias=os.lstat("/home")
        if (root.st_uid==0 and stat.S_ISDIR(root.st_mode) and not root.st_mode&0o022
                and alias.st_uid==0 and stat.S_ISLNK(alias.st_mode)
                and os.readlink("/home") in ("var/home","/var/home")
                and trusted_system_home(base[len("/home/"):].split("/",1)[0])):
            return "/var/home"+base[len("/home"):]
    except OSError:
        pass
    return base

def root_path():
    base=os.environ.get("XDG_DATA_HOME") or str(Path.home()/".local/share")
    owner.require(base.startswith("/") and base==os.path.normpath(base) and base!="/",
                  "INVALID_DATA_ROOT")
    base=canonical_system_home_alias(base)
    return str(Path(base)/"post-apollo"/"hologram")

def inspect_path(path, create=False):
    """Traverse descriptor-relatively; reject symlinks and unsafe leaf.
    Existing shared XDG directories need not be private, but application
    directories must be owned and not writable by other users."""
    parts=Path(path).parts[1:]
    with ExitStack() as stack:
        fd=os.open("/",os.O_DIRECTORY|os.O_RDONLY)
        stack.callback(os.close,fd)
        for i,part in enumerate(parts):
            app=i>=len(parts)-2
            leaf=i==len(parts)-1
            if create and leaf:
                try:
                    os.mkdir(part,0o700,dir_fd=fd)
                    os.fsync(fd)
                except FileExistsError:
                    raise owner.Rejected("STALE_STATE") from None
            try:
                child=owner.directory(fd,part,private=leaf)
            except FileNotFoundError:
                if not create:
                    return False
                # A fresh installation may not yet have its XDG base. Only
                # explicit Save can create missing directories beneath an
                # owned, non-other-writable existing parent.
                parent=os.fstat(fd)
                owner.require(parent.st_uid==os.getuid() and not parent.st_mode&0o022,
                              "UNSAFE_DATA_PARENT")
                try:
                    os.mkdir(part,0o700,dir_fd=fd)
                    os.fsync(fd)
                except FileExistsError:
                    if leaf:raise owner.Rejected("STALE_STATE") from None
                child=owner.directory(fd,part,private=leaf)
            fd=child
            stack.callback(os.close,fd)
            if app:
                st=os.fstat(fd)
                owner.require(st.st_uid==os.getuid() and not st.st_mode&0o022,
                              "UNSAFE_DIRECTORY")
    return True

def read_snapshot(path):
    try:
        if not inspect_path(path):
            return {**catalog.snapshot(),"userStatus":"empty","archiveReceipt":None,"archiveReason":None}
        snapshot=catalog.snapshot(path)
        if snapshot["userStatus"]=="unavailable" and snapshot["archiveReason"]=="MISSING_PACKAGE":
            if owner.initialization_pending(path):
                return {**snapshot,"userStatus":"empty","archiveReason":"BOOTSTRAP_PENDING"}
        return snapshot
    except (owner.Rejected,OSError) as exc:
        return {**catalog.snapshot(),"userStatus":"unavailable","archiveReceipt":None,
                "archiveReason":catalog.archive_reason(exc)}

def initialize_empty(path, exists):
    # The first explicit Save may resume a proven interrupted initialization.
    # The owner repeats that exact no-data check under the exclusive lock.
    if exists:
        owner.require(owner.initialization_pending(path),"STALE_STATE")
    else:
        inspect_path(path,create=True)
    initial=owner.run(path,{"operation":"initialize"})
    return {"generation":initial["state"]["generation"],"stateSha256":initial["stateSha256"]}


def target_fields(request,fields):
    """Allow legacy exact-ID requests and the new named user Save."""
    owner.require(owner.keys(request,*fields,"id") or owner.keys(request,*fields,"displayName"),
                  "INVALID_REQUEST")
    if "id" in request:
        ident=request["id"]
        owner.require(owner.valid_id(ident) and ident!=owner.ORIGINAL,"INVALID_ID")
        return ident,None
    title=request["displayName"]
    owner.require(owner.valid_display_name(title),"INVALID_DISPLAY_NAME")
    return None,title

def safe_slug(title):
    folded=unicodedata.normalize("NFKD",title).encode("ascii","ignore").decode("ascii").lower()
    slug=re.sub(r"[^a-z0-9]+","-",folded).strip("-")
    if not slug:slug="preset"
    if not slug[0].isalpha():slug="preset-"+slug
    return slug[:64].rstrip("-")

def resolve_target(state,domain,source,ident,title):
    if title is None:return ident
    # An exact existing source title means revise, never rename. A new title
    # means Save As, with deterministic internal slug collision handling.
    if source is not None and source["domain"]==domain and owner.display_name(state,source)==title:
        return source["id"]
    # Looks and Colors are distinct Archive collections. Identical human
    # titles across them are not ambiguous; enforce within each collection.
    collection=(owner.current_asset_refs(state,domain) if domain in owner.ASSET_CONTRACTS else
                owner.current_loadout_refs(state) if domain==owner.LOADOUT_DOMAIN else
                owner.current_form_refs(state) if domain==owner.FORM_DOMAIN else
                owner.current_look_refs(state) if domain==owner.LOOK_DOMAIN else owner.current_named_refs(state))
    owner.require(all(owner.display_key(owner.display_name(state,ref))!=owner.display_key(title)
                      for ref in collection),"PRESET_NAME_EXISTS")
    occupied={ref["id"] for ref in collection}|{owner.ORIGINAL,owner.look_contract.ROOT}
    base=safe_slug(title)
    if ((domain==owner.LOADOUT_DOMAIN and owner.factory_catalog.reserved_id(base,owner))
            or (domain in owner.ASSET_CONTRACTS and getattr(owner.ASSET_CONTRACTS[domain],"reserved_id",lambda _:False)(base))):
        base=("preset-"+base)[:64].rstrip("-")
    if base not in occupied:return base
    for index in range(2,132):
        suffix="-"+str(index)
        candidate=base[:64-len(suffix)].rstrip("-")+suffix
        if candidate not in occupied:return candidate
    raise owner.Rejected("PROFILE_CAPACITY")

def validate_save(request):
    ident,title=target_fields(request,("operation","draft","sourceKind","sourceRef","extraCount","expected"))
    owner.require(request["sourceKind"] in ("original","user")
                  and type(request["extraCount"]) is int and request["extraCount"]==0,
                  "UNSUPPORTED_AUTHORING_SWATCHES")
    draft=owner.normalize_color(request["draft"])
    owner.require(draft["version"]==2,"UNSUPPORTED_VERSION")
    source=request["sourceRef"]
    if request["sourceKind"]=="user":
        owner.require(owner.valid_ref(source,"colors") and source["id"]==draft["id"],
                      "INVALID_SOURCE_REFERENCE")
    else:
        owner.require(source is None,"INVALID_SOURCE_REFERENCE")
    expected=request["expected"]
    owner.require(expected is None or (owner.keys(expected,"generation","stateSha256")
        and owner.integer(expected["generation"]) and owner.sha(expected["stateSha256"])),
        "INVALID_STATE_RECEIPT")
    return ident,title,draft,source,expected

def save(path,request):
    ident,title,draft,source,expected=validate_save(request)
    exists=inspect_path(path)
    if expected is None:
        owner.require(source is None,"STALE_STATE")
        expected=initialize_empty(path,exists)
    else:
        owner.require(exists,"STALE_STATE")
    state=owner.run(path,{"operation":"state"})
    owner.require(expected=={"generation":state["state"]["generation"],
                  "stateSha256":state["stateSha256"]},"STALE_STATE")
    colors=state["state"]["profiles"]["colors"]
    if source is not None:
        source_history=colors.get(source["id"],[])
        owner.require(source_history and source_history[-1]==source,"STALE_SOURCE")
    ident=resolve_target(state["state"],"colors",source,ident,title)
    owner.require(ident not in state["state"]["profiles"].get(owner.AUTHORING_DOMAIN,{}),"PRESET_EXISTS")
    history=colors.get(ident,[])
    if history:
        # Existing identity may only be revised from its exact latest source.
        owner.require(source is not None and source==history[-1],"PRESET_EXISTS")
    publish={"operation":"publish","domain":"colors","id":ident,
        "expectedRevision":history[-1]["revision"] if history else None,
        "draft":draft,"expectedGeneration":expected["generation"],
        "expectedStateSha256":expected["stateSha256"]}
    if title is not None:publish["displayName"]=title
    out=owner.run(path,publish)
    ref=out["published"]
    verified=owner.run(path,{"operation":"open","ref":ref})
    return {"ok":True,"published":ref,"document":verified["document"],
            "displayName":owner.display_name(out["state"],ref),"snapshot":read_snapshot(path)}

def save_authoring(path,request):
    ident,title=target_fields(request,("operation","draft","sourceRef","expected"))
    draft=owner.normalize_authoring(request["draft"])
    source=request["sourceRef"]
    owner.require(source is None or (owner.valid_ref(source,owner.AUTHORING_DOMAIN)
                  and draft["id"]==source["id"]),"INVALID_SOURCE_REFERENCE")
    expected=request["expected"]
    owner.require(expected is None or (owner.keys(expected,"generation","stateSha256")
                  and owner.integer(expected["generation"]) and owner.sha(expected["stateSha256"])),
                  "INVALID_STATE_RECEIPT")
    # Source receipts are immutable authoring provenance, never interpreted as
    # authority to fetch or read a source path/image.
    provenance=draft["source"]
    if source is None and provenance["kind"]=="bundled":
        receipt=provenance["receipt"]
        selected=catalog.catalog.run({"operation":"inspect","id":receipt["catalogId"]})
        owner.require({"catalogId":receipt["catalogId"],
                       "catalogSha256":selected["catalogSha256"],
                       "entrySha256":selected["entrySha256"],
                       "provenance":selected["provenance"]}==receipt,"CATALOG_SOURCE_CHANGED")
    exists=inspect_path(path)
    if expected is None:
        owner.require(source is None and provenance["kind"]!="user","STALE_STATE")
        expected=initialize_empty(path,exists)
    else:
        owner.require(exists,"STALE_STATE")
    state=owner.run(path,{"operation":"state"})
    owner.require(expected=={"generation":state["state"]["generation"],
                  "stateSha256":state["stateSha256"]},"STALE_STATE")
    domains=state["state"]["profiles"]
    records=domains.get(owner.AUTHORING_DOMAIN,{})
    if source is not None:
        previous=records.get(source["id"],[])
        owner.require(previous and previous[-1]==source,"STALE_SOURCE")
        prior=owner.run(path,{"operation":"open","ref":source})["document"]
        owner.require(prior["source"]==provenance,"AUTHORING_SOURCE_CHANGED")
    elif provenance["kind"]=="user":
        ref=provenance["receipt"]
        previous=domains["colors"].get(ref["id"],[])
        owner.require(previous and previous[-1]==ref,"STALE_SOURCE")
    ident=resolve_target(state["state"],owner.AUTHORING_DOMAIN,source,ident,title)
    owner.require(ident not in domains["colors"],"PRESET_EXISTS")
    history=records.get(ident,[])
    if history:
        owner.require(source is not None and source==history[-1],"PRESET_EXISTS")
    publish={"operation":"publish","domain":owner.AUTHORING_DOMAIN,"id":ident,
        "expectedRevision":history[-1]["revision"] if history else None,"draft":draft,
        "expectedGeneration":expected["generation"],"expectedStateSha256":expected["stateSha256"]}
    if title is not None:publish["displayName"]=title
    out=owner.run(path,publish)
    ref=out["published"]
    verified=owner.run(path,{"operation":"open","ref":ref})
    return {"ok":True,"published":ref,"document":verified["document"],
            "displayName":owner.display_name(out["state"],ref),"snapshot":read_snapshot(path)}

def save_look(path,request):
    owner.require(owner.keys(request,"operation","displayName","draft","sourceRef","expected"),
        "INVALID_REQUEST")
    title=request["displayName"]
    owner.require(owner.valid_display_name(title),"INVALID_DISPLAY_NAME")
    draft=owner.look_contract.normalize_draft(request["draft"],owner)
    source=request["sourceRef"]
    owner.require(source is None or owner.valid_ref(source,owner.LOOK_DOMAIN),"INVALID_SOURCE_REFERENCE")
    expected=request["expected"]
    owner.require(expected is None or (owner.keys(expected,"generation","stateSha256")
        and owner.integer(expected["generation"]) and owner.sha(expected["stateSha256"])),
        "INVALID_STATE_RECEIPT")
    exists=inspect_path(path)
    if expected is None:
        owner.require(source is None,"STALE_STATE")
        expected=initialize_empty(path,exists)
    else:
        owner.require(exists,"STALE_STATE")
    state=owner.run(path,{"operation":"state"})
    owner.require(expected=={"generation":state["state"]["generation"],
        "stateSha256":state["stateSha256"]},"STALE_STATE")
    if source is not None:
        history=state["state"]["profiles"].get(owner.LOOK_DOMAIN,{}).get(source["id"],[])
        owner.require(history and history[-1]==source,"STALE_SOURCE")
    ident=resolve_target(state["state"],owner.LOOK_DOMAIN,source,None,title)
    out=owner.run(path,{"operation":"publish-look","id":ident,"displayName":title,
        "sourceRef":source,"draft":draft,"expectedGeneration":expected["generation"],
        "expectedStateSha256":expected["stateSha256"]})
    ref=out["published"]
    verified=owner.run(path,{"operation":"resolve-look","ref":ref})
    return {"ok":True,"published":ref,"document":verified["document"],
        "colorRef":verified["colorRef"],"palette":verified["palette"],
        "displayName":owner.display_name(out["state"],ref),"snapshot":read_snapshot(path)}



def save_asset(path,request):
    owner.require(owner.keys(request,"operation","domain","displayName","draft","sourceRef","expected"),"INVALID_REQUEST")
    domain,title,source=request["domain"],request["displayName"],request["sourceRef"]
    owner.require(type(domain) is str and domain in owner.ASSET_CONTRACTS,"UNSUPPORTED_PROFILE_DOMAIN")
    contract=owner.ASSET_CONTRACTS[domain]
    owner.require(owner.valid_display_name(title),"INVALID_DISPLAY_NAME")
    owner.require(not getattr(contract,"reserved_name",lambda *_:False)(title,owner),"IMMUTABLE_FACTORY")
    draft=contract.normalize(request["draft"],owner,False)
    owner.require(source is None or owner.valid_ref(source,domain),"INVALID_SOURCE_REFERENCE")
    expected=request["expected"]
    owner.require(expected is None or (owner.keys(expected,"generation","stateSha256")
        and owner.integer(expected["generation"]) and owner.sha(expected["stateSha256"])),"INVALID_STATE_RECEIPT")
    exists=inspect_path(path)
    if expected is None:
        owner.require(source is None,"STALE_STATE")
        expected=initialize_empty(path,exists)
    else:owner.require(exists,"STALE_STATE")
    state=owner.run(path,{"operation":"state"})
    owner.require(expected=={"generation":state["state"]["generation"],"stateSha256":state["stateSha256"]},"STALE_STATE")
    if source is not None:
        history=state["state"]["profiles"].get(domain,{}).get(source["id"],[])
        owner.require(history and history[-1]==source,"STALE_SOURCE")
    ident=resolve_target(state["state"],domain,source,None,title)
    out=owner.run(path,{"operation":"publish-asset","domain":domain,"id":ident,"displayName":title,"sourceRef":source,
        "draft":draft,"expectedGeneration":expected["generation"],"expectedStateSha256":expected["stateSha256"]})
    ref=out["published"];verified=owner.run(path,{"operation":"open","ref":ref})
    return {"ok":True,"published":ref,"document":verified["document"],
        "displayName":owner.display_name(out["state"],ref),"snapshot":read_snapshot(path)}

def open_asset(path,request):
    owner.require(owner.keys(request,"operation","ref") and owner.valid_ref(request["ref"])
        and request["ref"]["domain"] in owner.ASSET_CONTRACTS,"INVALID_ASSET_REFERENCE")
    owner.require(inspect_path(path),"ARCHIVE_STORAGE_MISSING")
    ref=request["ref"];domain=ref["domain"]
    state=owner.run(path,{"operation":"state"})
    history=state["state"]["profiles"].get(domain,{}).get(ref["id"],[])
    owner.require(history and history[-1]==ref,"STALE_SOURCE")
    result=owner.run(path,{"operation":"open","ref":ref})
    return {"ok":True,"entry":{"kind":"asset","ref":ref,"id":ref["id"],
        "name":owner.display_name(state["state"],ref),"document":result["document"]}}


def save_form(path,request):
    owner.require(owner.keys(request,"operation","displayName","draft","sourceRef","expected"),"INVALID_REQUEST")
    title=request["displayName"]
    owner.require(owner.valid_display_name(title),"INVALID_DISPLAY_NAME")
    draft=owner.form_contract.normalize(request["draft"],owner,False)
    source=request["sourceRef"]
    owner.require(source is None or owner.valid_ref(source,owner.FORM_DOMAIN),"INVALID_SOURCE_REFERENCE")
    expected=request["expected"]
    owner.require(expected is None or (owner.keys(expected,"generation","stateSha256")
        and owner.integer(expected["generation"]) and owner.sha(expected["stateSha256"])),"INVALID_STATE_RECEIPT")
    exists=inspect_path(path)
    if expected is None:
        owner.require(source is None and not draft["assembly"]["ingredients"],"STALE_STATE")
        expected=initialize_empty(path,exists)
    else:owner.require(exists,"STALE_STATE")
    state=owner.run(path,{"operation":"state"})
    owner.require(expected=={"generation":state["state"]["generation"],"stateSha256":state["stateSha256"]},"STALE_STATE")
    if source is not None:
        history=state["state"]["profiles"].get(owner.FORM_DOMAIN,{}).get(source["id"],[])
        owner.require(history and history[-1]==source,"STALE_SOURCE")
    ident=resolve_target(state["state"],owner.FORM_DOMAIN,source,None,title)
    out=owner.run(path,{"operation":"publish-form","id":ident,"displayName":title,"sourceRef":source,
        "draft":draft,"expectedGeneration":expected["generation"],"expectedStateSha256":expected["stateSha256"]})
    ref=out["published"]
    verified=owner.run(path,{"operation":"open","ref":ref})
    return {"ok":True,"published":ref,"document":verified["document"],
        "displayName":owner.display_name(out["state"],ref),"snapshot":read_snapshot(path)}

def open_form(path,request):
    owner.require(owner.keys(request,"operation","ref") and owner.valid_ref(request["ref"],owner.FORM_DOMAIN),
        "INVALID_FORM_REFERENCE")
    owner.require(inspect_path(path),"ARCHIVE_STORAGE_MISSING")
    state=owner.run(path,{"operation":"state"})
    ref=request["ref"]
    history=state["state"]["profiles"].get(owner.FORM_DOMAIN,{}).get(ref["id"],[])
    owner.require(history and history[-1]==ref,"STALE_SOURCE")
    result=owner.run(path,{"operation":"open","ref":ref})
    return {"ok":True,"entry":{"kind":"form","ref":ref,"id":ref["id"],
        "name":owner.display_name(state["state"],ref),"document":result["document"]}}

def save_loadout(path,request):
    editing=request["operation"]=="save-loadout-edit"
    starter=request["operation"]=="save-loadout-starter"
    owner.require(owner.keys(request,"operation","displayName","edit" if editing else "sharedLook" if starter else "draft","sourceRef","expected"),"INVALID_REQUEST")
    title=request["displayName"]
    owner.require(owner.valid_display_name(title),"INVALID_DISPLAY_NAME")
    draft=None if editing or starter else owner.loadout_contract.normalize(request["draft"],owner,False)
    source=request["sourceRef"];expected=request["expected"]
    if editing or starter:owner.require(source is not None,"INVALID_LOADOUT_ORIGIN")
    factory=owner.factory_catalog.builtin_ref(source,owner)
    builtin=owner.factory_catalog.resolve(source,owner) if factory else None
    if factory:
        owner.require((starter and source["version"]==3) or (editing and source["version"]==4),"INVALID_LOADOUT_ORIGIN")
        owner.require(owner.display_key(title)!=owner.display_key(builtin["name"]),"IMMUTABLE_FACTORY")
    owner.require(source is None or owner.valid_ref(source,owner.LOADOUT_DOMAIN),"INVALID_SOURCE_REFERENCE")
    owner.require(expected is None or (owner.keys(expected,"generation","stateSha256")
        and owner.integer(expected["generation"]) and owner.sha(expected["stateSha256"])),"INVALID_STATE_RECEIPT")
    exists=inspect_path(path)
    if expected is None:
        owner.require(source is None or factory,"STALE_STATE")
        if factory:
            if starter:owner.loadout_contract.starter_edit(builtin["document"],source,request["sharedLook"],owner)
            else:owner.loadout_contract.apply_edit(builtin["document"],source,request["edit"],owner)
        expected=initialize_empty(path,exists)
    else:owner.require(exists,"STALE_STATE")
    state=owner.run(path,{"operation":"state"})
    owner.require(expected=={"generation":state["state"]["generation"],"stateSha256":state["stateSha256"]},"STALE_STATE")
    if source is not None and not factory:
        history=state["state"]["profiles"].get(owner.LOADOUT_DOMAIN,{}).get(source["id"],[])
        owner.require(history and history[-1]==source,"STALE_SOURCE")
    if editing:
        original=builtin["document"] if factory else owner.run(path,{"operation":"open","ref":source})["document"]
        draft=owner.loadout_contract.apply_edit(original,source,request["edit"],owner)
    if starter:
        original=builtin["document"] if factory else owner.run(path,{"operation":"open","ref":source})["document"]
        draft=owner.loadout_contract.starter_edit(original,source,request["sharedLook"],owner)
    ident=resolve_target(state["state"],owner.LOADOUT_DOMAIN,None if factory else source,None,title)
    out=owner.run(path,{"operation":"publish-loadout","id":ident,"displayName":title,"sourceRef":source,
        "draft":draft,"expectedGeneration":expected["generation"],"expectedStateSha256":expected["stateSha256"]})
    ref=out["published"];verified=owner.run(path,{"operation":"open","ref":ref})
    return {"ok":True,"published":ref,"document":verified["document"],
        "displayName":owner.display_name(out["state"],ref),"snapshot":read_snapshot(path)}

def open_loadout(path,request):
    owner.require(owner.keys(request,"operation","ref") and owner.valid_ref(request["ref"],owner.LOADOUT_DOMAIN),"INVALID_LOADOUT_REFERENCE")
    ref=request["ref"]
    if owner.factory_catalog.builtin_ref(ref,owner):
        return {"ok":True,"entry":owner.factory_catalog.resolve(ref,owner)}
    owner.require(inspect_path(path),"ARCHIVE_STORAGE_MISSING")
    state=owner.run(path,{"operation":"state"})
    history=state["state"]["profiles"].get(owner.LOADOUT_DOMAIN,{}).get(ref["id"],[])
    owner.require(history and history[-1]==ref,"STALE_SOURCE")
    result=owner.run(path,{"operation":"open","ref":ref})
    return {"ok":True,"entry":{"kind":"loadout","ref":ref,"id":ref["id"],
        "name":owner.display_name(state["state"],ref),"document":result["document"]}}


def run(request):
    path=root_path()
    if request=={"operation":"read"}:
        return {"ok":True,"snapshot":read_snapshot(path)}
    owner.require(type(request) is dict,"INVALID_REQUEST")
    if request.get("operation")=="save":return save(path,request)
    if request.get("operation")=="save-authoring":return save_authoring(path,request)
    if request.get("operation")=="save-look":return save_look(path,request)
    if request.get("operation")=="save-asset":return save_asset(path,request)
    if request.get("operation")=="open-asset":return open_asset(path,request)
    if request.get("operation")=="save-form":return save_form(path,request)
    if request.get("operation")=="open-form":return open_form(path,request)
    if request.get("operation") in ("save-loadout","save-loadout-edit","save-loadout-starter"):return save_loadout(path,request)
    if request.get("operation")=="open-loadout":return open_loadout(path,request)
    if request.get("operation")=="preview-consumer":
        # Reuse the current exact receipt reader; the adapter has no writer.
        import consumer_preview_dispatch
        return consumer_preview_dispatch.preview(path,request)
    raise owner.Rejected("INVALID_REQUEST")

def main():
    import json
    try:
        # Fixed newline protocol shared with native QML Process; reject all
        # extra/malformed keys through the canonical bounded duplicate parser.
        request=owner.parse(sys.stdin.buffer.readline(owner.MAX_REQUEST+1).rstrip(b"\n"),owner.MAX_REQUEST)
        result=run(request)
    except (owner.Rejected,OSError,KeyError,TypeError,ValueError) as exc:
        result={"ok":False,"reason":catalog.archive_reason(exc)}
    print(json.dumps(result,ensure_ascii=False,allow_nan=False))
    return 0 if result["ok"] else 2

if __name__=="__main__":
    sys.exit(main())
