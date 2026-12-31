"""Nonsecret NetworkManager quarantine receipts. The profile remains NM-owned.
Atomic local journal contains only identity, CAS receipt, digest and phase.
No profile settings, passwords, secret values, SSID or names are stored here.
"""
import contextlib
import fcntl
import hashlib
import json
import os
from pathlib import Path
import re
import stat
import tempfile
import uuid

MARKER="post-apollo.network-trash"
SCHEMA="post-apollo.network-trash.v1"
MAX_ROWS=128
MAX_BYTES=128*1024
UUID=re.compile(r"^[0-9a-f-]{36}$")
TOKEN=re.compile(r"^[0-9a-f]{32}$")
DIGEST=re.compile(r"^[0-9a-f]{64}$")
PATH=re.compile(r"^/org/freedesktop/NetworkManager/Settings/[0-9]+$")
OWNER=re.compile(r"^:[0-9]+\.[0-9]+$")

class QuarantineError(Exception): pass

def marker_text(token,original,interface):
    return json.dumps({"schema":SCHEMA,"token":token,"autoconnect":original,"interface":interface},sort_keys=True,separators=(",",":"))

def parse_marker(value):
    if value is None:return None
    try:
        m=json.loads(value)
        if set(m)=={"schema","token","autoconnect","interface"} and m["schema"]==SCHEMA and TOKEN.fullmatch(m["token"]) and type(m["autoconnect"]) is bool and valid_interface(m["interface"]):return m
    except (TypeError,ValueError,AttributeError):pass
    return {"invalid":True}

def valid_interface(v):
    return v is None or isinstance(v,str) and 0<len(v)<=15 and not any(c.isspace() or c in "/:" for c in v)

def valid_receipt(r):
    if not isinstance(r,dict) or set(r)!={"id","path","owner","bus","token","autoconnect","interface","quarantineInterface","digest","originalDigest","version","phase"}:return False
    return (isinstance(r["id"],str) and UUID.fullmatch(r["id"]) and isinstance(r["path"],str) and PATH.fullmatch(r["path"])
            and isinstance(r["owner"],str) and OWNER.fullmatch(r["owner"]) and isinstance(r["bus"],str) and TOKEN.fullmatch(r["bus"])
            and isinstance(r["token"],str) and TOKEN.fullmatch(r["token"]) and type(r["autoconnect"]) is bool
            and valid_interface(r["interface"]) and re.fullmatch(r"pa-trash-[0-9a-f]{6}",r["quarantineInterface"]) and isinstance(r["originalDigest"],str) and DIGEST.fullmatch(r["originalDigest"])
            and isinstance(r["digest"],str) and DIGEST.fullmatch(r["digest"]) and type(r["version"]) is str and r["version"].isdigit() and 0<int(r["version"])<2**64
            and r["phase"] in {"pending","trashed","restoring","burning"})

class Store:
    def __init__(self,root=None):
        root=Path(root or os.environ.get("XDG_DATA_HOME") or Path.home()/".local/share")
        self.directory=root/"post-apollo-network-trash"
        self.path=self.directory/"receipts-v1.json"
    def _directory(self,create=False):
        if create:self.directory.mkdir(mode=0o700,parents=True,exist_ok=True)
        try:s=self.directory.lstat()
        except FileNotFoundError:return False
        if not stat.S_ISDIR(s.st_mode) or s.st_uid!=os.getuid() or s.st_mode&0o077:raise QuarantineError("NETWORK TRASH RECEIPT DIRECTORY UNSAFE")
        return True
    def load(self):
        if not self._directory():return {}
        try:fd=os.open(self.path,os.O_RDONLY|os.O_NOFOLLOW|os.O_NONBLOCK)
        except FileNotFoundError:return {}
        except OSError as exc:raise QuarantineError("NETWORK TRASH RECEIPT UNAVAILABLE") from exc
        try:
            s=os.fstat(fd)
            if not stat.S_ISREG(s.st_mode) or s.st_uid!=os.getuid() or s.st_mode&0o077 or s.st_size>MAX_BYTES:raise QuarantineError("NETWORK TRASH RECEIPT UNSAFE")
            doc=json.loads(os.read(fd,MAX_BYTES+1))
            if set(doc)!={"schema","rows"} or doc["schema"]!=SCHEMA or not isinstance(doc["rows"],dict) or len(doc["rows"])>MAX_ROWS or not all(k==r.get("id") and valid_receipt(r) for k,r in doc["rows"].items()):raise QuarantineError("NETWORK TRASH RECEIPT INVALID")
            return doc["rows"]
        except (ValueError,TypeError,AttributeError) as exc:raise QuarantineError("NETWORK TRASH RECEIPT INVALID") from exc
        finally:os.close(fd)
    @contextlib.contextmanager
    def locked(self):
        self._directory(True)
        fd=os.open(self.directory/"lock",os.O_CREAT|os.O_RDWR|os.O_NOFOLLOW|os.O_NONBLOCK,0o600)
        try:
            s=os.fstat(fd)
            if not stat.S_ISREG(s.st_mode) or s.st_uid!=os.getuid() or s.st_mode&0o077:raise QuarantineError("NETWORK TRASH LOCK UNSAFE")
            fcntl.flock(fd,fcntl.LOCK_EX|fcntl.LOCK_NB)
            yield self.load()
        except BlockingIOError as exc:raise QuarantineError("NETWORK TRASH BUSY // TRY AGAIN") from exc
        finally:os.close(fd)
    def save(self,rows):
        if len(rows)>MAX_ROWS or not all(k==r.get("id") and valid_receipt(r) for k,r in rows.items()):raise QuarantineError("NETWORK TRASH RECEIPT INVALID")
        raw=(json.dumps({"schema":SCHEMA,"rows":rows},sort_keys=True,separators=(",",":"))+"\n").encode()
        if len(raw)>MAX_BYTES:raise QuarantineError("NETWORK TRASH RECEIPT LIMIT")
        self._directory(True)
        fd,temp=tempfile.mkstemp(prefix=".receipt-",dir=self.directory)
        try:
            with os.fdopen(fd,"wb") as f:f.write(raw);f.flush();os.fsync(f.fileno())
            os.replace(temp,self.path)
            dfd=os.open(self.directory,os.O_RDONLY|os.O_DIRECTORY|os.O_NOFOLLOW)
            try:os.fsync(dfd)
            finally:os.close(dfd)
        finally:
            if os.path.exists(temp):os.unlink(temp)

def nonce():return uuid.uuid4().hex
