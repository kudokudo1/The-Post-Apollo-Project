"""Exact OpenVPN material custody for explicit local import Save.

Conventional NetworkManager user certificate directory; no reading arbitrary
referenced paths, no overwrite of another profile's material, no deletion
after a possibly dispatched AddConnection2.
"""
import base64
import hashlib
import json
import os
from pathlib import Path
import re
import stat
import uuid
from contextlib import ExitStack

LIMIT=2*1024*1024
MATERIAL_KEYS={"ca","cert","key","pkcs12","ta","secret","static-key","tls-crypt","tls-crypt-v2",
               "crl-verify-file","extra-certs"}
EXTRACTED=Path("/home/import/networkmanagement/certificates/nm-openvpn")
UUID=re.compile(r"[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\Z")
class MaterialError(Exception): pass

def refs(connection,kind):
    if kind!="openvpn":
        return {}
    vpn=connection.get_setting_vpn()
    data={k:vpn.get_data_item(k) for k in vpn.get_data_keys()}
    result={k:v for k,v in data.items() if k in MATERIAL_KEYS and v}
    if any(not isinstance(v,str) or len(v)>4096 or any(ord(c)<32 for c in v)
           or v.startswith(("pkcs11:","file:","http:","https:")) for v in result.values()):
        raise MaterialError("EXTERNAL_MATERIAL")
    return result

def read_exact(path):
    # Only isolated generated files are passed by child; parent explicit
    # external selections use the existing user-authorized file picker reader.
    fd=os.open(path,os.O_RDONLY|os.O_NOFOLLOW|os.O_NONBLOCK|os.O_CLOEXEC)
    try:
        s=os.fstat(fd)
        if not stat.S_ISREG(s.st_mode) or not 0<s.st_size<=LIMIT or s.st_uid!=os.getuid():
            raise MaterialError("EXTERNAL_MATERIAL")
        blob=os.read(fd,LIMIT+1)
        if len(blob)!=s.st_size:
            raise MaterialError("EXTERNAL_MATERIAL")
        return blob
    finally:os.close(fd)

def capture_generated(connection,kind,source):
    wanted=refs(connection,kind)
    generated={}
    paths=set()
    for key,path in wanted.items():
        candidate=Path(path)
        if candidate.parent==EXTRACTED and candidate.name and candidate.is_file():
            if candidate.is_symlink() or not re.fullmatch(r"[A-Za-z0-9_.-]{1,160}",candidate.name):
                raise MaterialError("EXTERNAL_MATERIAL")
            generated[key]=read_exact(candidate);paths.add(candidate)
    # No unaccounted files, symlinks, or unexpected writes from the parser.
    for root in (Path("/home/import"),Path("/tmp")):
        for path in root.rglob("*"):
            if path.is_symlink() or (not path.is_dir() and path not in paths and path!=Path(source)):
                raise MaterialError("EXTERNAL_MATERIAL")
    if sum(map(len,generated.values()))>LIMIT:
        raise MaterialError("EXTERNAL_MATERIAL")
    return generated

def pack(connection_bytes,generated):
    return json.dumps({"connection":base64.b64encode(connection_bytes).decode("ascii"),
                       "materials":{k:base64.b64encode(v).decode("ascii") for k,v in generated.items()}},
                      separators=(",",":")).encode("ascii")

def unpack(frame):
    if not 0<len(frame)<=6*LIMIT:
        raise MaterialError("IMPORT_REFUSED")
    try:
        doc=json.loads(frame)
        if set(doc)!={"connection","materials"} or not isinstance(doc["materials"],dict) or not set(doc["materials"])<=MATERIAL_KEYS:
            raise MaterialError("IMPORT_REFUSED")
        blob=base64.b64decode(doc["connection"],validate=True)
        data={k:base64.b64decode(v,validate=True) for k,v in doc["materials"].items()}
        if not 0<len(blob)<=LIMIT or any(not 0<len(v)<=LIMIT for v in data.values()) or sum(map(len,data.values()))>LIMIT:
            raise MaterialError("IMPORT_REFUSED")
        return blob,data
    except (ValueError,TypeError,KeyError,AttributeError):
        raise MaterialError("IMPORT_REFUSED") from None

def check_material(key,blob):
    # Keep native plugin's certificate/key container intact. Recognize
    # standard PEM headers or binary ASN.1 (DER/PKCS#12); no passphrase prompt.
    if key not in MATERIAL_KEYS or not 0<len(blob)<=LIMIT:
        raise MaterialError("INVALID_MATERIAL")
    head=blob[:512]
    if key=="static-key":
        # Current NetworkManager-openvpn uses static-key, not the legacy
        # secret spelling. Require its actual container, not a TLS crypt key.
        valid=b"BEGIN OpenVPN Static key V1" in head
    elif key in {"ta","secret","tls-crypt","tls-crypt-v2"}:
        valid=(b"BEGIN OpenVPN Static key V1" in head or b"BEGIN OpenVPN tls-crypt-v2" in head)
    elif key in {"ca","cert","extra-certs"}:
        valid=b"BEGIN CERTIFICATE" in head or blob[:1]==b"0"
    elif key=="key":
        valid=b"PRIVATE KEY-----" in head or blob[:1]==b"0"
    elif key=="crl-verify-file":
        valid=b"BEGIN X509 CRL" in head or blob[:1]==b"0"
    else:
        valid=blob[:1]==b"0"
    if not valid:
        raise MaterialError("INVALID_MATERIAL")
    return blob

def _open_owned_root(root,stack):
    if not root.is_absolute() or root!=Path(os.path.normpath(root)):
        raise MaterialError("MATERIAL_STORAGE_REFUSED")
    fd=os.open("/",os.O_RDONLY|os.O_DIRECTORY|os.O_CLOEXEC);stack.callback(os.close,fd)
    for part in root.parts[1:]:
        fd=os.open(part,os.O_RDONLY|os.O_DIRECTORY|os.O_NOFOLLOW|os.O_CLOEXEC,dir_fd=fd);stack.callback(os.close,fd)
    s=os.fstat(fd)
    if s.st_uid!=os.getuid() or s.st_mode&0o022:
        raise MaterialError("MATERIAL_STORAGE_REFUSED")
    return fd

class Custody:
    def __init__(self,identity,materials,references,root=None,replacement_version=None):
        if not UUID.fullmatch(identity) or not materials or not set(materials)<=MATERIAL_KEYS:
            raise MaterialError("MATERIAL_STORAGE_REFUSED")
        self.identity=identity
        self.materials={key:check_material(key,blob) for key,blob in materials.items()}
        if sum(map(len,self.materials.values()))>LIMIT:
            raise MaterialError("INVALID_MATERIAL")
        self.root=Path(root or os.environ.get("XDG_DATA_HOME") or Path.home()/".local/share")
        self.replacement_version=replacement_version
        self.saved_version=None
        if replacement_version is not None and (type(replacement_version) is not int or not 0<=replacement_version<2**64):
            raise MaterialError("MATERIAL_STORAGE_REFUSED")
        # A previously saved profile's original material directory is never
        # overwritten or deleted. Every replacement gets an independent
        # generation bound to the exact expected profile version.
        self.generation=uuid.uuid4().hex if replacement_version is not None else None
        name="post-apollo-"+identity
        if self.generation:name+="-replacement-"+str(replacement_version)+"-"+self.generation
        self.directory=self.root/"networkmanagement/certificates/nm-openvpn"/name
        self.stack=ExitStack();self.parent=None;self.fd=None;self.created=False
        self.names=[];self.dispatched=False
        self.references=references;self.files={}
        if set(references)!=set(materials):raise MaterialError("INVALID_MATERIAL")
    def install(self):
        try:
            fd=_open_owned_root(self.root,self.stack)
            for name in ("networkmanagement","certificates","nm-openvpn"):
                try:os.mkdir(name,0o700,dir_fd=fd);os.fsync(fd)
                except FileExistsError:pass
                fd=os.open(name,os.O_RDONLY|os.O_DIRECTORY|os.O_NOFOLLOW|os.O_CLOEXEC,dir_fd=fd)
                self.stack.callback(os.close,fd)
                s=os.fstat(fd)
                if s.st_uid!=os.getuid() or s.st_mode&0o022:
                    raise MaterialError("MATERIAL_STORAGE_REFUSED")
            self.parent=fd
            os.mkdir(self.directory.name,0o700,dir_fd=fd);self.created=True
            self.fd=os.open(self.directory.name,os.O_RDONLY|os.O_DIRECTORY|os.O_NOFOLLOW|os.O_CLOEXEC,dir_fd=fd)
            self.stack.callback(os.close,self.fd)
            paths={};by_reference={}
            for key,blob in self.materials.items():
                reference=self.references[key]
                if reference in by_reference:
                    name=by_reference[reference]
                    if self.files[name]!=blob:raise MaterialError("INVALID_MATERIAL")
                else:
                    # Alias references are semantic: PKCS#12 may be the
                    # same file for CA, certificate and key. Do not split.
                    extension=".p12" if key=="pkcs12" or reference.lower().endswith((".p12",".pfx","-pkcs12.pem")) else ".pem"
                    name=key+extension
                    f=os.open(name,os.O_WRONLY|os.O_CREAT|os.O_EXCL|os.O_NOFOLLOW|os.O_CLOEXEC,0o600,dir_fd=self.fd)
                    self.names.append(name)
                    with os.fdopen(f,"wb") as out:
                        out.write(blob);out.flush();os.fsync(out.fileno())
                    by_reference[reference]=name
                    self.files[name]=blob
                paths[key]=str(self.directory/name)
            self.receipt("prepared")
            os.fsync(self.fd);os.fsync(self.parent)
            return paths
        except (OSError,MaterialError):
            self.abort()
            raise MaterialError("MATERIAL_STORAGE_REFUSED") from None
    def receipt(self,phase):
        if self.fd is None:raise MaterialError("MATERIAL_STORAGE_REFUSED")
        # No original path, title or secret material in receipt.
        doc={"version":1,"profile":self.identity,"phase":phase,
             "files":{name:hashlib.sha256(self.files[name]).hexdigest()
                      for name in self.names}}
        if self.generation:
            doc.update(version=2,operation="replace-material",generation=self.generation,
                       expectedVersion=self.replacement_version)
            if self.saved_version is not None:doc["savedVersion"]=self.saved_version
        temp=".receipt-new"
        f=os.open(temp,os.O_WRONLY|os.O_CREAT|os.O_EXCL|os.O_NOFOLLOW|os.O_CLOEXEC,0o600,dir_fd=self.fd)
        try:
            with os.fdopen(f,"wb") as out:
                out.write(json.dumps(doc,separators=(",",":")).encode());out.flush();os.fsync(out.fileno())
            os.replace(temp,"receipt.json",src_dir_fd=self.fd,dst_dir_fd=self.fd);os.fsync(self.fd)
        finally:
            try:os.unlink(temp,dir_fd=self.fd)
            except FileNotFoundError:pass
    def verify(self):
        path_stat=self.directory.stat(follow_symlinks=False)
        held=os.fstat(self.fd)
        if (path_stat.st_dev,path_stat.st_ino)!=(held.st_dev,held.st_ino) or held.st_uid!=os.getuid() or held.st_mode&0o077:
            raise MaterialError("MATERIAL_STORAGE_REFUSED")
        for name,expected in self.files.items():
            fd=os.open(name,os.O_RDONLY|os.O_NOFOLLOW|os.O_NONBLOCK|os.O_CLOEXEC,dir_fd=self.fd)
            try:
                st=os.fstat(fd)
                if not stat.S_ISREG(st.st_mode) or st.st_uid!=os.getuid() or st.st_mode&0o077 or st.st_size!=len(expected):
                    raise MaterialError("MATERIAL_STORAGE_REFUSED")
                with os.fdopen(os.dup(fd),"rb") as f:
                    if f.read(LIMIT+1)!=expected:
                        raise MaterialError("MATERIAL_STORAGE_REFUSED")
            finally:os.close(fd)
    def before_dispatch(self):
        self.verify()
        self.receipt("dispatching")
        self.dispatched=True
    def complete(self,version=None):
        self.verify()
        if self.generation:
            if type(version) is not int or not self.replacement_version<version<2**64:
                raise MaterialError("MATERIAL_STORAGE_REFUSED")
            self.saved_version=version
        self.receipt("saved")
    def abort(self):
        # Only before any potentially effectful dispatch. Unknown result
        # must retain material rather than leave an actual profile dangling.
        if self.created and not self.dispatched and self.fd is not None:
            for name in self.names+["receipt.json",".receipt-new"]:
                try:os.unlink(name,dir_fd=self.fd)
                except FileNotFoundError:pass
            os.fsync(self.fd)
            os.rmdir(self.directory.name,dir_fd=self.parent);os.fsync(self.parent)
        self.stack.close()
    def close(self):
        self.stack.close()
