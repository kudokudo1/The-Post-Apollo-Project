#!/usr/bin/env python3
"""Local Creation Station color archive adapter. No theme activation.

The fixed application data path is derived from the process environment,
never from a UI request. The existing profile owner is the sole writer.
"""
import os
from pathlib import Path
import stat
import sys
from contextlib import ExitStack
import creation_catalog_read as catalog
import profile_store_candidate as owner

def root_path():
    base=os.environ.get("XDG_DATA_HOME") or str(Path.home()/".local/share")
    owner.require(base.startswith("/") and base==os.path.normpath(base) and base!="/",
                  "INVALID_DATA_ROOT")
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
            if create and app:
                try:
                    os.mkdir(part,0o700,dir_fd=fd)
                    os.fsync(fd)
                except FileExistsError:
                    if leaf:
                        raise owner.Rejected("STALE_STATE")
            try:
                fd=owner.directory(fd,part,private=leaf)
            except FileNotFoundError:
                if not create:
                    return False
                raise
            stack.callback(os.close,fd)
            if app:
                st=os.fstat(fd)
                owner.require(st.st_uid==os.getuid() and not st.st_mode&0o022,
                              "UNSAFE_DIRECTORY")
    return True

def read_snapshot(path):
    try:
        if not inspect_path(path):
            return {**catalog.snapshot(),"userStatus":"empty","archiveReceipt":None}
        return catalog.snapshot(path)
    except (owner.Rejected,OSError):
        return {**catalog.snapshot(),"userStatus":"unavailable","archiveReceipt":None}

def validate_save(request):
    owner.require(owner.keys(request,"operation","id","draft","sourceKind",
                             "sourceRef","extraCount","expected"),"INVALID_REQUEST")
    ident=request["id"]
    owner.require(owner.valid_id(ident) and ident!=owner.ORIGINAL,"INVALID_ID")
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
    return ident,draft,source,expected

def save(path,request):
    ident,draft,source,expected=validate_save(request)
    exists=inspect_path(path)
    if expected is None:
        owner.require(not exists and source is None,"STALE_STATE")
        inspect_path(path,create=True)
        initial=owner.run(path,{"operation":"initialize"})
        expected={"generation":initial["state"]["generation"],"stateSha256":initial["stateSha256"]}
    else:
        owner.require(exists,"STALE_STATE")
    state=owner.run(path,{"operation":"state"})
    owner.require(expected=={"generation":state["state"]["generation"],
                  "stateSha256":state["stateSha256"]},"STALE_STATE")
    colors=state["state"]["profiles"]["colors"]
    owner.require(ident not in state["state"]["profiles"].get(owner.AUTHORING_DOMAIN,{}),"PRESET_EXISTS")
    history=colors.get(ident,[])
    if source is not None:
        source_history=colors.get(source["id"],[])
        owner.require(source_history and source_history[-1]==source,"STALE_SOURCE")
    if history:
        # Existing identity may only be revised from its exact latest source.
        owner.require(source is not None and source==history[-1],"PRESET_EXISTS")
    out=owner.run(path,{"operation":"publish","domain":"colors","id":ident,
        "expectedRevision":history[-1]["revision"] if history else None,
        "draft":draft,"expectedGeneration":expected["generation"],
        "expectedStateSha256":expected["stateSha256"]})
    ref=out["published"]
    verified=owner.run(path,{"operation":"open","ref":ref})
    return {"ok":True,"published":ref,"document":verified["document"],
            "snapshot":read_snapshot(path)}

def save_authoring(path,request):
    owner.require(owner.keys(request,"operation","id","draft","sourceRef","expected"),
                  "INVALID_REQUEST")
    ident=request["id"]
    owner.require(owner.valid_id(ident) and ident!=owner.ORIGINAL,"INVALID_ID")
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
        owner.require(not exists and source is None and provenance["kind"]!="user","STALE_STATE")
        inspect_path(path,create=True)
        initial=owner.run(path,{"operation":"initialize"})
        expected={"generation":initial["state"]["generation"],"stateSha256":initial["stateSha256"]}
    else:
        owner.require(exists,"STALE_STATE")
    state=owner.run(path,{"operation":"state"})
    owner.require(expected=={"generation":state["state"]["generation"],
                  "stateSha256":state["stateSha256"]},"STALE_STATE")
    domains=state["state"]["profiles"]
    records=domains.get(owner.AUTHORING_DOMAIN,{})
    owner.require(ident not in domains["colors"],"PRESET_EXISTS")
    history=records.get(ident,[])
    if source is not None:
        previous=records.get(source["id"],[])
        owner.require(previous and previous[-1]==source,"STALE_SOURCE")
        prior=owner.run(path,{"operation":"open","ref":source})["document"]
        owner.require(prior["source"]==provenance,"AUTHORING_SOURCE_CHANGED")
    elif provenance["kind"]=="user":
        ref=provenance["receipt"]
        previous=domains["colors"].get(ref["id"],[])
        owner.require(previous and previous[-1]==ref,"STALE_SOURCE")
    if history:
        owner.require(source is not None and source==history[-1],"PRESET_EXISTS")
    out=owner.run(path,{"operation":"publish","domain":owner.AUTHORING_DOMAIN,"id":ident,
        "expectedRevision":history[-1]["revision"] if history else None,"draft":draft,
        "expectedGeneration":expected["generation"],"expectedStateSha256":expected["stateSha256"]})
    ref=out["published"]
    verified=owner.run(path,{"operation":"open","ref":ref})
    return {"ok":True,"published":ref,"document":verified["document"],"snapshot":read_snapshot(path)}

def run(request):
    path=root_path()
    if request=={"operation":"read"}:
        return {"ok":True,"snapshot":read_snapshot(path)}
    owner.require(type(request) is dict,"INVALID_REQUEST")
    if request.get("operation")=="save":return save(path,request)
    if request.get("operation")=="save-authoring":return save_authoring(path,request)
    raise owner.Rejected("INVALID_REQUEST")

def main():
    import json
    try:
        # Fixed newline protocol shared with native QML Process; reject all
        # extra/malformed keys through the canonical bounded duplicate parser.
        request=owner.parse(sys.stdin.buffer.readline(owner.MAX_REQUEST+1).rstrip(b"\n"),owner.MAX_REQUEST)
        result=run(request)
    except (owner.Rejected,OSError,KeyError,TypeError,ValueError) as exc:
        result={"ok":False,"reason":str(exc) if isinstance(exc,owner.Rejected) else "UNSAFE_OR_UNAVAILABLE_STORAGE"}
    print(json.dumps(result,ensure_ascii=False,allow_nan=False))
    return 0 if result["ok"] else 2

if __name__=="__main__":
    sys.exit(main())
