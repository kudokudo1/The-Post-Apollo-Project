#!/usr/bin/env python3
"""Offline data-only theme catalog and explicit H2b draft conversion.

No network, executable assets, arbitrary file path, storage writer, selection,
app reload, or theme/editor authority. Upstream swatches are not Post Apollo
semantic assignments until a caller explicitly reviews a mapping.
"""
import json
from pathlib import Path
import re
import sys

import profile_store_candidate as owner

CATALOG=Path(__file__).resolve().parents[2]/"services/hologram/catalog"
MAX_CATALOG=32*1024
MAX_REQUEST=16*1024
MAX_NOTICE=8*1024
MAX_ENTRIES=32
MAX_SWATCHES=64
NOTICE_FILES={"dracula":"dracula.txt","catppuccin":"catppuccin.txt",
              "tinted":"tinted.txt","rose-pine-base16":"rose-pine-base16.txt"}
ARTIST_ROLES=("red","yellow","green","omnitrix")
SURFACE_SLOTS=("foreground","background","secondarySurface")


def require(ok,reason):
    owner.require(ok,reason)


def text(value,limit):
    return (type(value) is str and 0<len(value)<=limit and
            not any(ord(c)<32 or ord(c)==127 or 0xD800<=ord(c)<=0xDFFF for c in value))


def read_bounded(path,limit):
    require(path.is_file() and not path.is_symlink(),"CATALOG_FILE_UNAVAILABLE")
    with path.open("rb") as inp:
        raw=inp.read(limit+1)
    require(0<len(raw)<=limit,"CATALOG_FILE_SIZE")
    return raw


def parse_catalog(raw):
    data=owner.parse(raw,MAX_CATALOG)
    require(owner.keys(data,"version","sources","licenses","entries") and
            type(data["version"]) is int and data["version"]==1,"INVALID_CATALOG")
    licenses=data["licenses"]
    require(type(licenses) is dict and set(licenses)==set(NOTICE_FILES),"INVALID_NOTICES")
    for ident,item in licenses.items():
        require(owner.keys(item,"file","sha256") and item["file"]==NOTICE_FILES[ident]
                and owner.sha(item["sha256"]),"INVALID_NOTICE")
    sources=data["sources"]
    require(type(sources) is dict and set(sources)==set(NOTICE_FILES),"INVALID_SOURCES")
    for ident,item in sources.items():
        require(owner.keys(item,"repository","commit","path","sourceSha256","notice")
                and text(item["repository"],128)
                and re.fullmatch(r"[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+",item["repository"])
                and not any(part in (".","..") for part in item["repository"].split("/"))
                and type(item["commit"]) is str and re.fullmatch(r"[0-9a-f]{40}",item["commit"])
                and text(item["path"],128) and re.fullmatch(r"[A-Za-z0-9_.-]+(?:/[A-Za-z0-9_.-]+)*",item["path"])
                and not any(part in (".","..") for part in item["path"].split("/"))
                and owner.sha(item["sourceSha256"]) and item["notice"]==ident,"INVALID_SOURCE")
    entries=data["entries"]
    require(type(entries) is list and 0<len(entries)<=MAX_ENTRIES,"INVALID_ENTRIES")
    known=set()
    roles=set(owner.seed_palette(2)["palette"])
    for entry in entries:
        require(owner.keys(entry,"id","name","author","variant","release","sources","swatches",
                           "roleCandidates","surfaceCandidates") and owner.valid_id(entry["id"])
                and entry["id"] not in known and text(entry["name"],120) and text(entry["author"],120)
                and entry["variant"] in ("dark","light") and text(entry["release"],64),"INVALID_ENTRY")
        known.add(entry["id"])
        origins=entry["sources"]
        require(type(origins) is list and 0<len(origins)<=4 and
                all(type(s) is str and s in sources for s in origins)
                and len(set(origins))==len(origins),"INVALID_ENTRY_SOURCES")
        swatches=entry["swatches"]
        require(type(swatches) is dict and 0<len(swatches)<=MAX_SWATCHES and
                all(text(k,40) and re.fullmatch(r"[A-Za-z][A-Za-z0-9 _-]*",k)
                    and type(v) is str and re.fullmatch(r"#[0-9a-fA-F]{6}",v)
                    for k,v in swatches.items()),"INVALID_SWATCHES")
        for key,allowed in (("roleCandidates",roles-set(ARTIST_ROLES)),("surfaceCandidates",set(SURFACE_SLOTS))):
            proposals=entry[key]
            require(type(proposals) is dict and set(proposals)<=allowed,"INVALID_PROPOSAL")
            for proposals_for_key in proposals.values():
                require(type(proposals_for_key) is list and 0<len(proposals_for_key)<=8
                        and all(type(s) is str and s in swatches for s in proposals_for_key)
                        and len(set(proposals_for_key))==len(proposals_for_key),"INVALID_PROPOSAL")
    return data


def load_catalog():
    raw=read_bounded(CATALOG/"catalog-v1.json",MAX_CATALOG)
    data=parse_catalog(raw)
    # Exact original complete permission notices accompany all source extracts.
    notices={}
    for ident,item in data["licenses"].items():
        notice=read_bounded(CATALOG/"licenses"/NOTICE_FILES[ident],MAX_NOTICE)
        require(owner.digest(notice)==item["sha256"],"NOTICE_DIGEST_MISMATCH")
        try:
            notices[ident]=notice.decode("utf-8")
        except UnicodeError:
            raise owner.Rejected("INVALID_NOTICE_ENCODING") from None
    return data,owner.digest(raw),notices


def source_details(data,notices,entry):
    return [{**data["sources"][ident],
             "sourceUrl":"https://github.com/"+data["sources"][ident]["repository"]+"/blob/"+
                data["sources"][ident]["commit"]+"/"+data["sources"][ident]["path"],
             "license":"MIT","noticeSha256":data["licenses"][ident]["sha256"],
             "noticeText":notices[ident]} for ident in entry["sources"]]


def find(data,ident):
    require(owner.valid_id(ident),"INVALID_CATALOG_ID")
    result=next((e for e in data["entries"] if e["id"]==ident),None)
    require(result is not None,"UNKNOWN_CATALOG_ID")
    return result


def entry_hash(entry):
    return owner.digest(owner.encode(entry))


def run(request):
    require(type(request) is dict,"INVALID_REQUEST")
    op=request.get("operation")
    data,catalog_hash,notices=load_catalog()
    if op=="browse":
        require(owner.keys(request,"operation"),"INVALID_REQUEST")
        return {"catalogSha256":catalog_hash,
                "entries":[{k:e[k] for k in ("id","name","author","variant","release")}|
                    {"entrySha256":entry_hash(e),"swatchCount":len(e["swatches"])}
                    for e in data["entries"]]}
    if op=="inspect":
        require(owner.keys(request,"operation","id"),"INVALID_REQUEST")
        entry=find(data,request["id"])
        return {"catalogSha256":catalog_hash,"entrySha256":entry_hash(entry),"entry":entry,
                "provenance":source_details(data,notices,entry),
                "artistReviewRoles":list(ARTIST_ROLES),
                "surfaceCandidatesAreNotSemanticAssignments":True}
    if op=="derive":
        require(owner.keys(request,"operation","id","targetId","mapping",
                           "expectedCatalogSha256","expectedEntrySha256"),"INVALID_REQUEST")
        entry=find(data,request["id"])
        require(request["expectedCatalogSha256"]==catalog_hash and
                request["expectedEntrySha256"]==entry_hash(entry),"CATALOG_REVIEW_CHANGED")
        target=request["targetId"]
        require(owner.valid_id(target) and target!=owner.ORIGINAL,"INVALID_TARGET_ID")
        mapping=request["mapping"]
        seed=owner.seed_palette(2)
        original=seed["palette"]
        require(type(mapping) is dict and 0<len(mapping)<=len(original)
                and set(mapping)<=set(original)
                and all(type(v) is str and v in entry["swatches"] for v in mapping.values()),
                "INVALID_MAPPING")
        palette=dict(original)
        review=[]
        for role,previous in original.items():
            source=mapping.get(role)
            if source is not None:
                raw=entry["swatches"][source]
                palette[role]=raw.upper()
            review.append({"role":role,"original":previous,"swatch":source,
                           "value":palette[role],"inherited":source is None})
        draft=owner.normalize_color({"version":2,"id":target,"revision":0,"palette":palette})
        # The receipt is deliberately separate from the H2b typed color
        # record; publishing the record remains a caller-reviewed operation.
        return {"draft":draft,"review":review,
                "derivation":{"catalogId":entry["id"],"catalogName":entry["name"],
                    "catalogAuthor":entry["author"],"catalogSha256":catalog_hash,
                    "entrySha256":entry_hash(entry),"targetId":target,
                    "draftSha256":owner.digest(owner.encode(draft)),
                    "mapping":dict(mapping),"provenance":source_details(data,notices,entry)}}
    raise owner.Rejected("UNKNOWN_OPERATION")


def cli():
    try:
        raw=sys.stdin.buffer.read(MAX_REQUEST+1)
        reply=run(owner.parse(raw,MAX_REQUEST))
        print(json.dumps({"ok":True,**reply},ensure_ascii=False,allow_nan=False))
    except (owner.Rejected,OSError,TypeError,KeyError) as exc:
        print(json.dumps({"ok":False,"reason":str(exc) if isinstance(exc,owner.Rejected)
                          else "CATALOG_UNAVAILABLE"}))
        return 2
    return 0


if __name__=="__main__":
    raise SystemExit(cli())
