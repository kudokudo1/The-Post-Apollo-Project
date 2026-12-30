"""Notes single-writer admission. JSON remains authoritative in N3g.

Only the upgraded shell cooperates with this lock. No SQLite activation,
no live freeze CLI, no automatic migration or rollback. Same-user malicious
processes and old shell binaries are outside this advisory-lock boundary.
"""
import base64
from urllib.parse import urlsplit, unquote
import fcntl
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import re
import secrets
import stat
import sys
from contextlib import contextmanager

spec=importlib.util.spec_from_file_location("migration",Path(__file__).with_name("record_migration_rehearsal.py"))
migration=importlib.util.module_from_spec(spec)
spec.loader.exec_module(migration)
Rejected=migration.Rejected

def sibling(name):
    spec=importlib.util.spec_from_file_location(name,Path(__file__).with_name(name+".py"))
    module=importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module

attachment_storage=sibling("attachment_storage")
attachment_media=sibling("attachment_media")

@contextmanager
def attachment_errors():
    try: yield
    except (attachment_storage.AttachmentRejected,attachment_media.MediaRejected) as e:
        raise Rejected(str(e)) from None
MAX_SOURCE=migration.MAX_SOURCE
MAX_FRAME=8*1024*1024
# Operator authorization required before changing this release hold.
PRODUCTION_ATTACHMENT_RELEASED=True
SOURCE="apollo-hub-notes-v1.json"
LOCK="apollo-hub-notes-writer.lock"
OWNER="apollo-hub-notes-authority.json"
SQLITE="apollo-hub-notes-v2.sqlite3"
JSON_OWNER=b'{"version":1,"owner":"JSON"}\n'
STRICT_OWNER=b'{"version":2,"owner":"JSON","attachments":"strict"}\n'

def digest(raw):
    return "ABSENT" if raw is None else hashlib.sha256(raw).hexdigest()

def read_file(path,limit,private=False):
    try:
        fd=os.open(path,os.O_RDONLY|os.O_NOFOLLOW|os.O_NONBLOCK)
    except FileNotFoundError:
        return None
    with os.fdopen(fd,"rb") as inp:
        st=os.fstat(inp.fileno())
        if (not stat.S_ISREG(st.st_mode) or st.st_uid!=os.getuid() or st.st_nlink!=1
                or st.st_mode&0o022 or (private and st.st_mode&0o077) or st.st_size>limit):
            raise Rejected("UNSAFE_STORAGE_FILE")
        raw=inp.read(limit+1)
        end=os.fstat(inp.fileno())
        if (len(raw)!=st.st_size or len(raw)>limit or
                (st.st_mtime_ns,st.st_ctime_ns,st.st_size)!=(end.st_mtime_ns,end.st_ctime_ns,end.st_size)):
            raise Rejected("SOURCE_CHANGED")
        return raw

def exists(path):
    try: path.lstat(); return True
    except FileNotFoundError: return False

def atomic(root,name,raw,expected=None):
    # Under the ownership lock. Do not replace a changed preimage.
    temp=root/("."+name+"."+secrets.token_hex(16)+".tmp")
    migration.exclusive(temp,raw)
    try:
        if read_file(root/name,MAX_SOURCE,private=name==OWNER)!=expected:
            raise Rejected("SOURCE_CHANGED")
        os.replace(temp,root/name)
        migration.sync_dir(root)
    finally:
        if exists(temp):
            temp.unlink()
            migration.sync_dir(root)

@contextmanager
def ownership(root, *, initialize=True):
    if not isinstance(root,Path) or not root.is_absolute():
        raise Rejected("INVALID_DATA_DIRECTORY")
    if initialize:
        root.mkdir(mode=0o700,parents=True,exist_ok=True)
    elif not exists(root):
        raise Rejected("AUTHORITY_NOT_INITIALIZED")
    if root.resolve(strict=True)!=root:
        raise Rejected("UNSAFE_DATA_DIRECTORY")
    st=root.lstat()
    if not stat.S_ISDIR(st.st_mode) or st.st_uid!=os.getuid() or st.st_mode&0o022:
        raise Rejected("UNSAFE_DATA_DIRECTORY")
    created=False
    flags=os.O_NOFOLLOW|os.O_NONBLOCK
    if initialize:
        flags|=os.O_RDWR
        try:
            fd=os.open(root/LOCK,flags|os.O_CREAT|os.O_EXCL,0o600)
            created=True
        except FileExistsError:
            fd=os.open(root/LOCK,flags)
    else:
        try:
            fd=os.open(root/LOCK,flags|os.O_RDONLY)
        except FileNotFoundError:
            raise Rejected("AUTHORITY_NOT_INITIALIZED") from None
    try:
        info=os.fstat(fd)
        if (not stat.S_ISREG(info.st_mode) or info.st_uid!=os.getuid()
                or info.st_mode&0o077 or info.st_nlink!=1):
            raise Rejected("UNSAFE_WRITER_LOCK")
        try: fcntl.flock(fd,fcntl.LOCK_EX|fcntl.LOCK_NB)
        except BlockingIOError: raise Rejected("WRITER_BUSY") from None
        # A missing marker after initial admission is recovery, never fallback.
        marker=read_file(root/OWNER,4096,private=True)
        if marker is None:
            if not created or exists(root/SQLITE) or any(
                    exists(root/(SQLITE+s)) for s in ("-wal","-shm","-journal")):
                raise Rejected("AUTHORITY_RECOVERY_REQUIRED")
            os.fsync(fd)
            migration.sync_dir(root)
            migration.exclusive(root/OWNER,JSON_OWNER)
            marker=JSON_OWNER
        if marker not in (JSON_OWNER,STRICT_OWNER) or exists(root/SQLITE) or any(
                exists(root/(SQLITE+s)) for s in ("-wal","-shm","-journal")):
            raise Rejected("JSON_AUTHORITY_LOCKED")
        yield marker
    finally:
        os.close(fd)

def current(root):
    raw=read_file(root/SOURCE,MAX_SOURCE)
    if raw is not None:
        try: text=raw.decode("utf-8",errors="strict")
        except UnicodeError: raise Rejected("INVALID_SOURCE_UTF8") from None
        if migration.store.units(text)>1048576:
            raise Rejected("LEGACY_FILE_LIMIT")
    return raw

def load(root,*,include_policy=False):
    with ownership(root) as marker:
        raw=current(root)
        result={"source":None if raw is None else raw.decode("utf-8"),"sourceHash":digest(raw)}
        if include_policy: result["attachmentPolicy"]="strict" if marker==STRICT_OWNER else "legacy"
        return result

NOTE_PROJECTION_FIELDS=("id","title","revision","body")


def acquire_note_projection(root, expected, note_id, revision, fields):
    """Internal Notes acquisition, not a grant or external endpoint.

    The trusted owner supplies the reviewed source hash and exact saved scope.
    Use the same writer lock and canonical parser, but never initialize storage.
    The returned detached projection is current only at acquisition; Connections
    must independently authorize and fence release. No live CLI operation.
    """
    if (type(expected) is not str or not re.fullmatch(r"[0-9a-f]{64}",expected)
            or not migration.store.identifier(note_id,"n")
            or not migration.store.integer(revision,1,migration.store.MAX_ID)
            or type(fields) is not tuple or not 1<=len(fields)<=len(NOTE_PROJECTION_FIELDS)
            or any(type(f) is not str or f not in NOTE_PROJECTION_FIELDS for f in fields)
            or fields!=tuple(f for f in NOTE_PROJECTION_FIELDS if f in fields)):
        raise Rejected("INVALID_NOTE_SCOPE")
    with ownership(root,initialize=False):
        raw=current(root)
        if raw is None or digest(raw)!=expected:
            raise Rejected("SOURCE_CHANGED")
        _,model=migration.legacy(raw)
        note=next((n for n in model["notes"] if n["id"]==note_id),None)
        if note is None or note["revision"]!=revision:
            raise Rejected("NOTE_SCOPE_CHANGED")
        return {f:note[f] for f in fields}


def check_note_scope(root, expected, scope):
    """Local verification only. Never return the acquired values or issue a grant."""
    if (type(scope) is not dict or set(scope)!={"note","revision","fields"}
            or type(scope["fields"]) is not list or not 1<=len(scope["fields"])<=4):
        raise Rejected("INVALID_NOTE_SCOPE")
    acquire_note_projection(root,expected,scope["note"],scope["revision"],tuple(scope["fields"]))
    return {"sourceHash":expected,"note":scope["note"],"revision":scope["revision"],
            "fields":list(scope["fields"])}


def save(root,expected,text,*,attachment_candidate=False):
    if type(expected) is not str or not re.fullmatch(r"(?:ABSENT|[0-9a-f]{64})",expected):
        raise Rejected("INVALID_SOURCE_HASH")
    if type(text) is not str:
        raise Rejected("INVALID_SOURCE")
    try: raw=text.encode("utf-8",errors="strict")
    except UnicodeError: raise Rejected("INVALID_SOURCE_UTF8") from None
    # Validate the canonical serialized document independently before replacing.
    _,model=migration.legacy(raw)
    with ownership(root) as marker:
        previous=current(root)
        if digest(previous)!=expected:
            raise Rejected("SOURCE_CHANGED")
        # Ordinary saves must not introduce unresolved reserved references.
        # Preserve legacy literal references until explicitly edited; do not
        # silently grandfather a new occurrence in another note.
        with attachment_errors():
            if attachment_candidate or marker==STRICT_OWNER:
                attachment_storage.validate_references_locked(root,model,attachment_media.validate)
            else:
                previous_model=migration.legacy(previous)[1] if previous is not None else {"notes":[]}
                attachment_storage.validate_new_references_locked(root,previous_model,model,attachment_media.validate)
        atomic(root,SOURCE,raw,previous)
        if current(root)!=raw:
            # This may be a committed write. Do not report a clean rejection.
            raise OSError("readback mismatch")
        return {"sourceHash":digest(raw)}

def import_attachment_candidate(root,expected,kind,raw,*,require_strict=False):
    """Explicit candidate operation, not exposed through the live CLI."""
    if type(expected) is not str or not re.fullmatch(r"(?:ABSENT|[0-9a-f]{64})",expected):
        raise Rejected("INVALID_SOURCE_HASH")
    with ownership(root) as marker,attachment_errors():
        if require_strict and marker!=STRICT_OWNER: raise Rejected("ATTACHMENT_NOT_ACTIVATED")
        if digest(current(root))!=expected:
            raise Rejected("SOURCE_CHANGED")
        ref=attachment_storage.publish_locked(root,kind,raw,attachment_media.validate)
        return {"ref":ref,"sourceHash":expected,"bytes":len(raw)}

def resolve_attachment_candidate(root,ref,*,require_strict=False):
    """Internal candidate retrieval, not a caller authorization grant."""
    with ownership(root) as marker,attachment_errors():
        if require_strict and marker!=STRICT_OWNER: raise Rejected("ATTACHMENT_NOT_ACTIVATED")
        raw=attachment_storage.resolve_locked(root,ref,attachment_media.validate)
        return raw

def inspect_attachment_candidate(root,expected):
    with ownership(root),attachment_errors():
        if digest(current(root))!=expected:
            raise Rejected("SOURCE_CHANGED")
        return attachment_storage.inspect_recovery_locked(root,attachment_media.validate)

def recover_attachment_candidate(root,expected,*,review_hash=None,require_strict=False):
    """Explicit recovery under existing writer lock; no live CLI."""
    with ownership(root) as marker,attachment_errors():
        if require_strict and marker!=STRICT_OWNER: raise Rejected("ATTACHMENT_NOT_ACTIVATED")
        if digest(current(root))!=expected:
            raise Rejected("SOURCE_CHANGED")
        return attachment_storage.recover_locked(root,attachment_media.validate,review_hash=review_hash)

def strict_preflight_locked(root,raw):
    """Validate existing notebook and every published asset without cleanup."""
    model=migration.legacy(raw)[1] if raw is not None else {"notes":[]}
    count=0
    total=0
    with attachment_storage.directory_locked(root) as fd:
        if fd is not None:
            items=attachment_storage.inventory_locked(fd)
            for name in sorted(items):
                image=attachment_storage.read_locked(fd,name)
                attachment_media.validate(name.rsplit(".",1)[1],image)
            count=len(items)
            total=sum(items.values())
    attachment_storage.validate_references_locked(root,model,attachment_media.validate)
    return {"notes":len(model["notes"]),"references":len(attachment_storage.references(model)),
            "assets":count,"assetBytes":total}

def inspect_strict_attachment_candidate(root,expected):
    """Candidate inspection; an existing authority must already be initialized."""
    if not exists(root/OWNER) or not exists(root/LOCK):
        raise Rejected("AUTHORITY_NOT_INITIALIZED")
    with ownership(root) as marker,attachment_errors():
        raw=current(root)
        if digest(raw)!=expected:
            raise Rejected("SOURCE_CHANGED")
        return {"sourceHash":expected,"attachmentPolicy":"strict" if marker==STRICT_OWNER else "legacy",
                **strict_preflight_locked(root,raw)}

ACTIVATION_BACKUP="apollo-hub-notes-attachment-preactivation-v1.json"
MAX_ACTIVATION_BACKUP=32*1024*1024

def activation_snapshot_locked(root,raw,marker):
    """Bounded, exact byte snapshot under the existing writer lock."""
    strict_preflight_locked(root,raw)
    assets={}
    with attachment_storage.directory_locked(root) as fd:
        if fd is not None:
            for name in sorted(attachment_storage.inventory_locked(fd)):
                assets[name]=base64.b64encode(attachment_storage.read_locked(fd,name)).decode("ascii")
    snapshot={"version":1,"sourceHash":digest(raw),
              "source":None if raw is None else base64.b64encode(raw).decode("ascii"),
              "owner":base64.b64encode(marker).decode("ascii"),"assets":assets}
    encoded=(json.dumps(snapshot,sort_keys=True,separators=(",",":"))+"\n").encode("ascii")
    if len(encoded)>MAX_ACTIVATION_BACKUP:
        raise Rejected("BACKUP_LIMIT")
    return encoded

def read_general_capture_snapshot_locked(root, expected, marker):
    """One exact bounded current JSON + asset snapshot, under existing lock.

    Caller owns the N3g lock. This creates no artifact, receipt or grant.
    The disposable general capture rehearsal uses the same byte builder.
    """
    raw=current(root)
    if digest(raw)!=expected:
        raise Rejected("SOURCE_CHANGED")
    with attachment_errors():
        encoded=activation_snapshot_locked(root,raw,marker)
    if digest(current(root))!=expected:
        raise Rejected("SOURCE_CHANGED")
    return encoded


def observe_capture_scope(root, expected):
    """No-write preflight for the already reviewed canonical Notes source.

    Only status and bounded snapshot byte length cross the owner boundary.
    No destination is selected; no snapshot is retained or transferable.
    """
    recovery=sibling("recovery_status_candidate")
    out={**recovery._status(),"captureScopeStatus":"NOT_INSPECTED","snapshotBytes":0}
    try:
        with ownership(root,initialize=False) as marker:
            raw=current(root)
            if digest(raw)!=expected:
                out["sourceStatus"]="SOURCE_CHANGED"
                return out
            if raw is not None:
                migration.legacy(raw)
            out["sourceStatus"]="JSON_SOURCE_EMPTY" if raw is None else "JSON_REVIEWED_SOURCE"
            try:
                encoded=read_general_capture_snapshot_locked(root,expected,marker)
            except (OSError,ValueError,TypeError,KeyError,UnicodeError,RecursionError) as error:
                if isinstance(error,Rejected) and str(error)=="SOURCE_CHANGED":
                    out["sourceStatus"]="SOURCE_CHANGED"
                else:
                    out["captureScopeStatus"]="JSON_ASSET_SCOPE_REVIEW_REQUIRED"
                return out
            out["captureScopeStatus"]="JSON_ASSET_SCOPE_REVIEWED"
            out["snapshotBytes"]=len(encoded)
            return out
    except (OSError,ValueError,TypeError,KeyError,UnicodeError,RecursionError) as error:
        out["sourceStatus"]=recovery._source_error(sys.modules[__name__],error)
        return out


def observe_capture_destination(root, expected, path):
    """Review one explicitly selected PC directory using this owner.

    The destination remains untouched. A receipt is a local point-in-time
    identity only, not a permission, durable capture or NAS enrollment.
    """
    destination=sibling("local_backup_destination_review")
    recovery=sibling("recovery_status_candidate")
    scope={**recovery._status(),"captureScopeStatus":"NOT_INSPECTED","snapshotBytes":0}
    result={"version":1,"owner":"notes","statusOnly":True,
            "destinationStatus":"SCOPE_REVIEW_REQUIRED","path":None,"directoryIdentity":None,"scope":scope}
    try:
        with ownership(root,initialize=False) as marker:
            raw=current(root)
            if digest(raw)!=expected:
                scope["sourceStatus"]="SOURCE_CHANGED"
                return result
            if raw is not None:
                migration.legacy(raw)
            scope["sourceStatus"]="JSON_SOURCE_EMPTY" if raw is None else "JSON_REVIEWED_SOURCE"
            try:
                snapshot=read_general_capture_snapshot_locked(root,expected,marker)
            except (OSError,ValueError,TypeError,KeyError,UnicodeError,RecursionError) as error:
                if isinstance(error,Rejected) and str(error)=="SOURCE_CHANGED":
                    scope["sourceStatus"]="SOURCE_CHANGED"
                else:
                    scope["captureScopeStatus"]="JSON_ASSET_SCOPE_REVIEW_REQUIRED"
                return result
            scope["captureScopeStatus"]="JSON_ASSET_SCOPE_REVIEWED"
            scope["snapshotBytes"]=len(snapshot)
            try:
                reviewed=destination.review_directory(root,path,len(snapshot))
            except destination.DestinationRejected as error:
                result["destinationStatus"]=str(error)
                return result
            if digest(current(root))!=expected:
                scope.update(sourceStatus="SOURCE_CHANGED",captureScopeStatus="NOT_INSPECTED",snapshotBytes=0)
                return result
            result.update(reviewed,destinationStatus="PC_LOCAL_DIRECTORY_REVIEWED")
            return result
    except (OSError,ValueError,TypeError,KeyError,UnicodeError,RecursionError) as error:
        scope.update(sourceStatus=recovery._source_error(sys.modules[__name__],error),
                     captureScopeStatus="NOT_INSPECTED",snapshotBytes=0)
        return result


def prepare_attachment_backup_candidate(root,expected,*,reuse_exact=False):
    """Explicit offline candidate; no overwrite, no activation."""
    with ownership(root) as marker,attachment_errors():
        raw=current(root)
        if digest(raw)!=expected: raise Rejected("SOURCE_CHANGED")
        if marker!=JSON_OWNER: raise Rejected("ATTACHMENT_ALREADY_STRICT")
        encoded=activation_snapshot_locked(root,raw,marker)
        path=root/ACTIVATION_BACKUP
        try: migration.exclusive(path,encoded)
        except FileExistsError:
            if not reuse_exact or read_file(path,MAX_ACTIVATION_BACKUP,private=True)!=encoded:
                raise Rejected("BACKUP_ALREADY_EXISTS") from None
        if read_file(path,MAX_ACTIVATION_BACKUP,private=True)!=encoded:
            raise OSError("backup readback mismatch")
        return {"sourceHash":expected,"backupHash":digest(encoded),"backupBytes":len(encoded)}

def archive_activation_backup_candidate(root,expected,backup_hash):
    """Offline operator recovery primitive; never invoked automatically.

    Preserve the reviewed backup bytes under a content-addressed name before
    clearing the active backup slot. A crash between copy and removal leaves
    both copies; a repeat verifies the archived bytes before proceeding.
    """
    if type(backup_hash) is not str or not re.fullmatch(r"[0-9a-f]{64}",backup_hash):
        raise Rejected("INVALID_BACKUP_HASH")
    with ownership(root) as marker,attachment_errors():
        if marker!=JSON_OWNER: raise Rejected("ATTACHMENT_ALREADY_STRICT")
        if digest(current(root))!=expected: raise Rejected("SOURCE_CHANGED")
        path=root/ACTIVATION_BACKUP
        raw=read_file(path,MAX_ACTIVATION_BACKUP,private=True)
        if raw is None: raise Rejected("BACKUP_REQUIRED")
        if digest(raw)!=backup_hash: raise Rejected("BACKUP_CHANGED")
        archive=root/(ACTIVATION_BACKUP+"."+backup_hash+".retained")
        try: migration.exclusive(archive,raw)
        except FileExistsError:
            if read_file(archive,MAX_ACTIVATION_BACKUP,private=True)!=raw:
                raise Rejected("BACKUP_ARCHIVE_CONFLICT") from None
        if read_file(archive,MAX_ACTIVATION_BACKUP,private=True)!=raw:
            raise OSError("backup archive readback mismatch")
        migration.sync_dir(root)
        if read_file(path,MAX_ACTIVATION_BACKUP,private=True)!=raw:
            raise Rejected("BACKUP_CHANGED")
        path.unlink()
        migration.sync_dir(root)
        return {"sourceHash":expected,"backupHash":backup_hash,"archive":archive.name}

def activate_from_backup_candidate(root,expected,backup_hash):
    """Offline candidate activation, bound to verified backup and current bytes."""
    if type(backup_hash) is not str or not re.fullmatch(r"[0-9a-f]{64}",backup_hash):
        raise Rejected("INVALID_BACKUP_HASH")
    with ownership(root) as marker,attachment_errors():
        raw=current(root)
        if digest(raw)!=expected: raise Rejected("SOURCE_CHANGED")
        if marker!=JSON_OWNER: raise Rejected("ATTACHMENT_ALREADY_STRICT")
        backup=read_file(root/ACTIVATION_BACKUP,MAX_ACTIVATION_BACKUP,private=True)
        if backup is None: raise Rejected("BACKUP_REQUIRED")
        if digest(backup)!=backup_hash: raise Rejected("BACKUP_CHANGED")
        if activation_snapshot_locked(root,raw,marker)!=backup:
            raise Rejected("ACTIVATION_REVIEW_CHANGED")
        atomic(root,OWNER,STRICT_OWNER,marker)
        if read_file(root/OWNER,4096,private=True)!=STRICT_OWNER:
            raise OSError("strict policy readback mismatch")
        return {"sourceHash":expected,"attachmentPolicy":"strict","backupHash":backup_hash}

def admit_strict_attachment_candidate(root,expected):
    """Offline candidate transition; deliberately not exposed by CLI.
    All existing reserved references must resolve before policy changes.
    Older writers reject the new owner marker instead of bypassing checks.
    """
    with ownership(root) as marker, attachment_errors():
        raw=current(root)
        if digest(raw)!=expected:
            raise Rejected("SOURCE_CHANGED")
        strict_preflight_locked(root,raw)
        if marker!=STRICT_OWNER:
            atomic(root,OWNER,STRICT_OWNER,marker)
        if read_file(root/OWNER,4096,private=True)!=STRICT_OWNER:
            raise OSError("strict policy readback mismatch")
        return {"sourceHash":expected,"attachmentPolicy":"strict"}

def freeze_json(root,expected):
    """Offline primitive for future explicit cutover. Not exposed by CLI."""
    with ownership(root) as owner_marker:
        if owner_marker==STRICT_OWNER:
            raise Rejected("ATTACHMENT_MIGRATION_NOT_READY")
        raw=current(root)
        if digest(raw)!=expected:
            raise Rejected("SOURCE_CHANGED")
        if raw is not None: migration.legacy(raw)
        marker=(json.dumps({"version":1,"owner":"FROZEN","sourceHash":expected},
                           separators=(",",":"))+"\n").encode("ascii")
        atomic(root,OWNER,marker,JSON_OWNER)
        if read_file(root/OWNER,4096,private=True)!=marker:
            raise OSError("freeze readback mismatch")
        return raw

def selected_attachment(url):
    if type(url) is not str or len(url)>16384:
        raise Rejected("INVALID_PATH")
    parsed=urlsplit(url)
    if parsed.scheme!="file" or parsed.netloc not in ("","localhost") or parsed.query or parsed.fragment:
        raise Rejected("LOCAL_FILE_REQUIRED")
    value=unquote(parsed.path,encoding="utf-8",errors="strict")
    if not value.startswith("/") or "\x00" in value:
        raise Rejected("INVALID_PATH")
    path=Path(value)
    kind=path.suffix.lower()[1:]
    if kind not in ("png","svg","jpg","jpeg","webp","gif","bmp","tif","tiff"):
        raise Rejected("MEDIA_REJECTED")
    raw=read_file(path,attachment_storage.MAX_BYTES)
    if raw is None: raise Rejected("MISSING_ASSET")
    if kind=="png":
        with attachment_errors():
            raw=attachment_media.normalize_selected_png(raw)
    elif kind!="svg":
        with attachment_errors():
            raw=attachment_media.normalize_raster(kind,raw)
        kind="png"
    return kind,raw

def candidate_transport(root,req):
    """Explicit candidate frame; no live UI activation or external callers."""
    # Only a disposable marked root can exercise this transport.
    if root.parent!=Path("/tmp") or not root.name.startswith("pa-notes-r1d3e-") or root.resolve(strict=True)!=root:
        raise Rejected("ATTACHMENT_TRANSPORT_DISABLED")
    if read_file(root/"attachment-transport.fixture",128,private=True)!=b"R1d3e disposable transport\n":
        raise Rejected("ATTACHMENT_TRANSPORT_DISABLED")
    op=req["op"]; value=req["source"]; expected=req["expected"]
    if op in ("attachment_preflight","attachment_backup","attachment_activate"):
        if type(expected) is not str or not re.fullmatch(r"(?:ABSENT|[0-9a-f]{64})",expected):
            raise Rejected("INVALID_ATTACHMENT_FRAME")
        if op=="attachment_activate":
            return activate_from_backup_candidate(root,expected,value)
        if value is not None: raise Rejected("INVALID_ATTACHMENT_FRAME")
        if op=="attachment_preflight":
            return inspect_strict_attachment_candidate(root,expected)
        return prepare_attachment_backup_candidate(root,expected)
    if op=="attachment_select":
        kind,raw=selected_attachment(value)
        return import_attachment_candidate(root,expected,kind,raw)
    if op=="attachment_import":
        if type(value) is not dict or set(value)!={"kind","base64"} or type(value["base64"]) is not str or len(value["base64"])>4*((attachment_storage.MAX_BYTES+2)//3):
            raise Rejected("INVALID_ATTACHMENT_FRAME")
        try: raw=base64.b64decode(value["base64"],validate=True)
        except (ValueError,TypeError): raise Rejected("INVALID_ATTACHMENT_FRAME") from None
        return import_attachment_candidate(root,expected,value["kind"],raw)
    if op=="attachment_resolve":
        if expected is not None: raise Rejected("INVALID_ATTACHMENT_FRAME")
        raw=resolve_attachment_candidate(root,value)
        return {"ref":value,"bytes":len(raw),"base64":base64.b64encode(raw).decode("ascii")}
    if op in ("attachment_inspect","attachment_recover"):
        if type(expected) is not str or not re.fullmatch(r"(?:ABSENT|[0-9a-f]{64})",expected):
            raise Rejected("INVALID_ATTACHMENT_FRAME")
        if op=="attachment_inspect":
            if value is not None: raise Rejected("INVALID_ATTACHMENT_FRAME")
            return {"sourceHash":expected,**inspect_attachment_candidate(root,expected)}
        if type(value) is not str or not re.fullmatch(r"[0-9a-f]{64}",value):
            raise Rejected("INVALID_ATTACHMENT_FRAME")
        result=recover_attachment_candidate(root,expected,review_hash=value)
        return {"sourceHash":expected,"reviewHash":value,**result}
    if op=="attachment_save":
        return save(root,expected,value,attachment_candidate=True)
    raise Rejected("INVALID_ATTACHMENT_FRAME")

# Production-shaped dispatch remains unreachable from the installed CLI.
# Only the future reviewed admission path may expose this function.
def production_attachment_dispatch(root,req):
    op=req["op"]; value=req["source"]; expected=req["expected"]
    if not exists(root/OWNER) or not exists(root/LOCK):
        raise Rejected("AUTHORITY_NOT_INITIALIZED")
    if op=="attachment_resolve":
        if expected is not None: raise Rejected("INVALID_ATTACHMENT_FRAME")
        raw=resolve_attachment_candidate(root,value,require_strict=True)
        return {"ref":value,"bytes":len(raw),"base64":base64.b64encode(raw).decode("ascii")}
    if type(expected) is not str or not re.fullmatch(r"(?:ABSENT|[0-9a-f]{64})",expected):
        raise Rejected("INVALID_ATTACHMENT_FRAME")
    if op=="attachment_preflight" and value is None:
        return inspect_strict_attachment_candidate(root,expected)
    if op=="attachment_backup" and value is None:
        return prepare_attachment_backup_candidate(root,expected,reuse_exact=True)
    if op=="attachment_activate":
        return activate_from_backup_candidate(root,expected,value)
    if op=="attachment_select":
        # Check activation before opening a selected external file; recheck
        # under the mutation lock when publishing.
        with ownership(root) as marker:
            if marker!=STRICT_OWNER: raise Rejected("ATTACHMENT_NOT_ACTIVATED")
            if digest(current(root))!=expected: raise Rejected("SOURCE_CHANGED")
        kind,raw=selected_attachment(value)
        return import_attachment_candidate(root,expected,kind,raw,require_strict=True)
    if op=="attachment_inspect" and value is None:
        # Read-only recovery inspection also helps diagnose preactivation
        # interrupted assets, without granting deletion authority.
        return {"sourceHash":expected,**inspect_attachment_candidate(root,expected)}
    if op=="attachment_recover" and type(value) is str and re.fullmatch(r"[0-9a-f]{64}",value):
        return {"sourceHash":expected,"reviewHash":value,
                **recover_attachment_candidate(root,expected,review_hash=value,require_strict=True)}
    raise Rejected("INVALID_ATTACHMENT_FRAME")

def main():
    # Data directory is supplied by the installed singleton, not a user note.
    if len(sys.argv)!=2: return 2
    try:
        root=Path(sys.argv[1])
        frame=sys.stdin.buffer.readline(MAX_FRAME+1)
        if len(frame)>MAX_FRAME or not frame.endswith(b"\n"): return 2
        req=json.loads(frame)
        if type(req) is not dict or set(req)!={"id","op","expected","source"}: return 2
        token=req["id"]
        op=req["op"]
        if type(token) is not str or not re.fullmatch(r"[1-9][0-9]{0,14}",token): return 2
        if op not in ("load","save","ai_scope_check","recovery_status","capture_scope_review","capture_destination_review","pc_enrollment_prepare","pc_enrollment_confirm","pc_enrollment_status","pc_history_prepare","pc_history_confirm","pc_history_status","pc_recovery_preview","pc_history_audit","pc_recovery_plan","pc_recovery_target_review","pc_recovery_copy_review","pc_recovery_candidate_status","attachment_import","attachment_resolve","attachment_save","attachment_select","attachment_inspect","attachment_recover","attachment_preflight","attachment_backup","attachment_activate"): return 2
        try:
            if op=="load":
                if req["expected"] is not None or req["source"] is not None: return 2
                data=load(root,include_policy=True)
            elif op=="save": data=save(root,req["expected"],req["source"])
            elif op=="ai_scope_check":
                # The local check uses the canonical duplicate-key rejecting decoder.
                strict=migration.decode(frame)
                data=check_note_scope(root,strict["expected"],strict["source"])
            elif op=="recovery_status":
                # Explicit JSON-owner observation only: no initialization,
                # migration path, branch bytes, checkpoint locator or key.
                strict=migration.decode(frame)
                expected=strict["expected"]
                if strict["source"] is not None: return 2
                if type(expected) is not str or not re.fullmatch(r"(?:ABSENT|[0-9a-f]{64})",expected):
                    raise Rejected("INVALID_SOURCE_HASH")
                data=sibling("recovery_status_candidate").observe_json_recovery(
                    root,expected,_owner=sys.modules[__name__])
            elif op=="capture_scope_review":
                strict=migration.decode(frame)
                expected=strict["expected"]
                if strict["source"] is not None: return 2
                if type(expected) is not str or not re.fullmatch(r"(?:ABSENT|[0-9a-f]{64})",expected):
                    raise Rejected("INVALID_SOURCE_HASH")
                data=observe_capture_scope(root,expected)
            elif op=="capture_destination_review":
                strict=migration.decode(frame)
                expected=strict["expected"]
                if type(expected) is not str or not re.fullmatch(r"(?:ABSENT|[0-9a-f]{64})",expected):
                    raise Rejected("INVALID_SOURCE_HASH")
                if type(strict["source"]) is not str or len(strict["source"])>2000: return 2
                data=observe_capture_destination(root,expected,strict["source"])
            elif op in ("pc_enrollment_prepare","pc_enrollment_confirm","pc_enrollment_status"):
                strict=migration.decode(frame)
                expected=strict["expected"]
                if type(expected) is not str or not re.fullmatch(r"(?:ABSENT|[0-9a-f]{64})",expected):
                    raise Rejected("INVALID_SOURCE_HASH")
                enrollment=sibling("pc_destination_enrollment")
                try:
                    if op=="pc_enrollment_status":
                        if strict["source"] is not None: return 2
                        data=enrollment.status(root,sys.modules[__name__])
                    elif op=="pc_enrollment_prepare":
                        data=enrollment.prepare(root,expected,strict["source"],sys.modules[__name__])
                    else:
                        data=enrollment.enroll(root,expected,strict["source"],sys.modules[__name__])
                except (OSError,ValueError,TypeError,KeyError,RecursionError):
                    raise Rejected("ENROLLMENT_OUTCOME_UNCONFIRMED_REVIEW_STATUS") from None
            elif op in ("pc_history_prepare","pc_history_confirm","pc_history_status"):
                strict=migration.decode(frame)
                expected=strict["expected"]
                if type(expected) is not str or not re.fullmatch(r"(?:ABSENT|[0-9a-f]{64})",expected):
                    raise Rejected("INVALID_SOURCE_HASH")
                history=sibling("pc_backup_history")
                try:
                    if op=="pc_history_status":data=history.inspect(root,strict["source"],sys.modules[__name__])
                    elif op=="pc_history_prepare":data=history.prepare(root,expected,strict["source"],sys.modules[__name__])
                    else:data=history.capture(root,expected,strict["source"],sys.modules[__name__])
                except (OSError,ValueError,TypeError,KeyError,RecursionError):
                    raise Rejected("BACKUP_OUTCOME_UNCONFIRMED_REVIEW_HISTORY") from None
            elif op in ("pc_recovery_preview","pc_recovery_plan"):
                strict=migration.decode(frame)
                expected=strict["expected"]
                if type(expected) is not str or not re.fullmatch(r"(?:ABSENT|[0-9a-f]{64})",expected):
                    raise Rejected("INVALID_SOURCE_HASH")
                data=sibling("pc_recovery_preview").preview(root,expected,strict["source"],sys.modules[__name__],plan_only=op=="pc_recovery_plan")
            elif op=="pc_history_audit":
                strict=migration.decode(frame)
                expected=strict["expected"]
                if type(expected) is not str or not re.fullmatch(r"(?:ABSENT|[0-9a-f]{64})",expected):
                    raise Rejected("INVALID_SOURCE_HASH")
                # Historical audit reads archived records only, not current
                # note bodies. The loaded source is a UI request context.
                data=sibling("pc_history_integrity_audit").audit(root,strict["source"],sys.modules[__name__])
            elif op in ("pc_recovery_target_review","pc_recovery_copy_review","pc_recovery_candidate_status"):
                strict=migration.decode(frame)
                expected=strict["expected"]
                if type(expected) is not str or not re.fullmatch(r"(?:ABSENT|[0-9a-f]{64})",expected):
                    raise Rejected("INVALID_SOURCE_HASH")
                target=sibling("pc_detached_recovery_target")
                if op=="pc_recovery_target_review":data=target.review(root,expected,strict["source"],sys.modules[__name__])
                elif op=="pc_recovery_copy_review":data=target.acknowledge(root,expected,strict["source"],sys.modules[__name__])
                else:data=target.inspect_candidate(root,strict["source"],sys.modules[__name__])
            else:
                # Preserve the disposable fixture path; production release is
                # independent and must be explicitly authorized.
                if root.parent==Path("/tmp") and root.name.startswith("pa-notes-r1d3e-"):
                    data=candidate_transport(root,req)
                elif PRODUCTION_ATTACHMENT_RELEASED:
                    data=production_attachment_dispatch(root,req)
                else:
                    raise Rejected("ATTACHMENT_TRANSPORT_DISABLED")
            reply={"id":token,"op":op,"ok":True,"data":data,"error":""}
        except Rejected as e:
            reply={"id":token,"op":op,"ok":False,"data":None,"error":str(e)}
        print(json.dumps(reply,ensure_ascii=True,separators=(",",":")))
        return 0
    except (OSError,ValueError,TypeError,RecursionError):
        # No confirmation means the caller must reconcile from disk.
        return 3

if __name__=="__main__":
    sys.exit(main())
