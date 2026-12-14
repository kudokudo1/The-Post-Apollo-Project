"""Shared offline conversion and candidate verification; no live path selection."""
import hashlib
import json
from pathlib import Path
import re
import subprocess

from .TaskHierarchySqliteR3c2 import check,initialize,m10l,validate
from .custody import LIMIT,read_bytes,write_new
from .observation import observe,identity
from .projection import legacy_projection
from .transport import unique

def digest(raw):return hashlib.sha256(raw).hexdigest()

def plan(raw):
    check(type(raw) is bytes and 0<len(raw)<=LIMIT,"INVALID_SOURCE")
    raw.decode("utf-8",errors="strict")
    result=subprocess.run(["node",str(Path(__file__).resolve().with_name("hierarchy_r3c3_migration_oracle.cjs"))],
                          input=raw,capture_output=True,check=True,timeout=10)
    p=json.loads(result.stdout,object_pairs_hook=unique)
    check(p.get("ok") is True,"SOURCE_REJECTED")
    check(p["sourceDigest"]==digest(raw),"SOURCE_DIGEST_MISMATCH")
    validate(p["state"])
    check(legacy_projection(p["state"])==p["normalized"],"SOURCE_PROJECTION_MISMATCH")
    return p

def staging_paths(root):
    check(isinstance(root,Path) and root.is_absolute() and root.resolve()==root
          and re.fullmatch(r"tasks-migration-stage-[A-Za-z0-9_-]+",root.name) is not None,
          "EXPLICIT_STAGING_DIRECTORY_REQUIRED")
    m10l._validator._owned_private_directory(root)
    return (root/"source-export.backup",root/"hierarchy-r3c2.db",root/"candidate-receipt.json")

def stage_export(root,raw,expected_source_digest):
    """Exclusive candidate creation from supplied bytes, never from a live path.

    A failed or interrupted stage preserves any created artifacts for review.
    A receipt is an observation, not authorization to install or activate.
    """
    backup,db,receipt=staging_paths(root)
    check(not any(root.iterdir()),"STAGING_DIRECTORY_NOT_EMPTY")
    check(type(expected_source_digest) is str and re.fullmatch(r"[0-9a-f]{64}",expected_source_digest)
          and type(raw) is bytes and digest(raw)==expected_source_digest,"STALE_SOURCE")
    p=plan(raw)
    write_new(backup,raw)
    result=initialize(db,p["state"])
    current=observe(db)
    check(current["result"]==result and result["state"]==p["state"]
          and read_bytes(backup)==raw and not current["history"]["undo"]
          and not current["history"]["redo"],"CANDIDATE_READBACK_FAILED")
    info={"format":"tasks-offline-candidate-v1","sourceDigest":expected_source_digest,
          "identity":identity(current),"tasks":len(p["normalized"]["tasks"]),
          "projects":len(p["normalized"]["projects"]),"origins":len(p["state"]["origins"]),
          "writeReady":False,"activationAuthorized":False}
    write_new(receipt,m10l._canonical_bytes(info))
    check(verify_candidate(root,expected_source_digest)==info,"CANDIDATE_RECEIPT_MISMATCH")
    return info

def verify_candidate(root,expected_source_digest):
    backup,db,receipt=staging_paths(root)
    raw=read_bytes(backup)
    check(type(expected_source_digest) is str and digest(raw)==expected_source_digest,"STALE_SOURCE")
    p=plan(raw)
    current=observe(db)
    check(current["result"]["state"]==p["state"] and not current["history"]["undo"]
          and not current["history"]["redo"],"CANDIDATE_CHANGED")
    info={"format":"tasks-offline-candidate-v1","sourceDigest":expected_source_digest,
          "identity":identity(current),"tasks":len(p["normalized"]["tasks"]),
          "projects":len(p["normalized"]["projects"]),"origins":len(p["state"]["origins"]),
          "writeReady":False,"activationAuthorized":False}
    check(read_bytes(receipt)==m10l._canonical_bytes(info),"CANDIDATE_RECEIPT_MISMATCH")
    return info
