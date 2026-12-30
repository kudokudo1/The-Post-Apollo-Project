"""One read-only Hologram consumer preview envelope; never apply authority."""
import copy
import hashlib
import re

import profile_store_candidate as owner
import creation_archive


def palette_for(document,ref):
    """Exact reference and existing Loadout normalization; no new schema."""
    owner.require(owner.valid_ref(ref,owner.LOADOUT_DOMAIN) and type(document) is dict
                  and all(key in document for key in ("id","version","revision"))
                  and owner.reference(owner.LOADOUT_DOMAIN,document)==ref,"PROFILE_REFERENCE_CHANGED")
    version=ref["version"]
    if version in (1,2,3):
        owner.require(owner.loadout_contract.normalize(document,owner)==document,"INVALID_LOADOUT_DOCUMENT")
    elif version==4:
        owner.require(owner.factory_catalog.builtin_ref(ref,owner)
                      and owner.factory_catalog.resolve(ref,owner)["document"]==document,"UNKNOWN_BUNDLED_LOADOUT")
    else:
        raise owner.Rejected("UNSUPPORTED_LOADOUT_VERSION")
    palette=(document["sharedLook"]["sections"]["color"]["document"]["palette"]
             if version==3 else document["palette"])
    owner.require(type(palette) is dict and set(palette)==set(owner.loadout_contract.PALETTE)
                  and all(type(value) is str and re.fullmatch(r"#[0-9A-Fa-f]{6}",value)
                          for value in palette.values()),"CONSUMER_RGB_PALETTE_REQUIRED")
    return {role:value.upper() for role,value in palette.items()}


def open_loadout(store,ref):
    """Read exact current admitted/bundled reference through existing owner."""
    response=creation_archive.open_loadout(store,{"operation":"open-loadout","ref":ref})
    entry=response["entry"]
    owner.require(entry["ref"]==ref,"PROFILE_REFERENCE_CHANGED")
    document=entry["document"]
    palette_for(document,ref)
    return document


def artifact(filename,mediaType,text):
    owner.require(type(filename) is str and re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9._-]{0,95}",filename)
                  and type(mediaType) is str and re.fullmatch(r"[a-zA-Z0-9.+-]+/[a-zA-Z0-9.+-]+",mediaType)
                  and type(text) is str and len(text.encode("utf-8"))<=128*1024,"INVALID_CONSUMER_ARTIFACT")
    return {"filename":filename,"mediaType":mediaType,"text":text,
            "sha256":hashlib.sha256(text.encode("utf-8")).hexdigest()}


def envelope(ref,targetFamily,mappings,artifacts,baseSources,omissions):
    owner.require(owner.valid_ref(ref,owner.LOADOUT_DOMAIN)
                  and type(targetFamily) is str and re.fullmatch(r"[a-z0-9][a-z0-9-]{0,63}",targetFamily),"INVALID_CONSUMER_TARGET")
    owner.require(type(mappings) is list and 0<len(mappings)<=256
                  and all(owner.keys(row,"property","role","value")
                          and type(row["property"]) is str and 0<len(row["property"])<=128
                          and row["role"] in owner.loadout_contract.PALETTE
                          and type(row["value"]) is str and re.fullmatch(r"#[0-9A-F]{6}",row["value"])
                          for row in mappings)
                  and len({row["property"] for row in mappings})==len(mappings),"INVALID_CONSUMER_MAPPING")
    owner.require(type(artifacts) is list and 0<len(artifacts)<=8
                  and all(owner.keys(row,"filename","mediaType","text","sha256")
                          and artifact(row["filename"],row["mediaType"],row["text"])==row for row in artifacts)
                  and len({row["filename"] for row in artifacts})==len(artifacts),"INVALID_CONSUMER_ARTIFACT")
    owner.require(type(baseSources) is list and 0<len(baseSources)<=16
                  and all(type(row) is dict and {"repository","revision","path"}<=set(row)
                          and set(row)<={"repository","revision","path","blobSha","sha256"}
                          and all(type(value) is str and 0<len(value)<=256 for value in row.values())
                          and ("blobSha" in row or "sha256" in row)
                          and ("blobSha" not in row or re.fullmatch(r"[0-9a-f]{40}",row["blobSha"]))
                          and ("sha256" not in row or re.fullmatch(r"[0-9a-f]{64}",row["sha256"]))
                          for row in baseSources),"INVALID_CONSUMER_PROVENANCE")
    owner.require(type(omissions) is list and 0<len(omissions)<=64
                  and all(type(value) is str and 0<len(value)<=256 for value in omissions)
                  and len(set(omissions))==len(omissions),"INVALID_CONSUMER_OMISSIONS")
    return {"kind":"hologram-consumer-preview","version":1,"sourceRef":copy.deepcopy(ref),
            "targetFamily":targetFamily,"coverage":"palette-only","semanticMappings":copy.deepcopy(mappings),
            "artifacts":copy.deepcopy(artifacts),"baseSources":copy.deepcopy(baseSources),
            "omissions":omissions[:],"reviewRequired":True,"canApply":False,"activeEligible":False}
