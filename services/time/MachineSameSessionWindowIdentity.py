"""Ordinary TimeW, exact mapped-window continuity within ONE compositor life.

No browser access, content, title/URL matching, app persistence or UC grant.
Only existing owner-local Sway IPC metadata and an optional atomic checkpoint
sidecar. No raw PID, compositor ID, socket path or lifetime is stored.
"""
from __future__ import annotations

from collections import Counter
import hashlib
import json
import os
from pathlib import Path
import re
import socket
import sqlite3
import stat
import struct
from types import SimpleNamespace
import uuid

from MachineCheckpointStore import connect, StoreError

KIND="machine-ordinary-same-session-window-v1"
FIELD="post_apollo_window_lifetime"
TABLE="machine_checkpoint_same_session_v1"
MAX_WINDOWS=512
MAX_NODES=4096
MAX_DEPTH=48
MAX_RECEIPT_BYTES=128000
HEX=re.compile(r"[0-9a-f]{64}\Z")
MAX_CON_ID=2**31-3  # Sway IPC signed id; top two i3 scratchpad IDs reserved
MAX_LIFETIME=2**64-1
HEADER=struct.Struct("=6sII")
COMMAND=re.compile(
    r"\[con_id=([1-9][0-9]{0,9})\] (?:"
    r"move container to output [A-Za-z0-9_.:-]{1,64}|"
    r"resize set [1-9][0-9]{0,5} px [1-9][0-9]{0,5} px|"
    r"move absolute position -?[0-9]{1,6} px -?[0-9]{1,6} px|"
    r"move --no-auto-back-and-forth container to workspace [1-9][0-9]{0,2})\Z")


class IdentityError(ValueError):
    pass


def _sha(value):
    return hashlib.sha256(value).hexdigest()


def _json(value):
    return json.dumps(value,sort_keys=True,separators=(",",":"),ensure_ascii=False,allow_nan=False).encode("utf-8")


def _session_socket():
    """Bind to the actual inherited Unix peer, not a guessed socket/PID.
    The same verified connection can send a fixed command later; a replacement
    compositor cannot receive it even if the filesystem path is recycled.
    """
    value=os.environ.get("SWAYSOCK","")
    path=Path(value)
    if not value or not path.is_absolute() or path.is_symlink():
        raise IdentityError("CURRENT COMPOSITOR RECEIPT UNAVAILABLE")
    try:
        a=path.stat()
        if not stat.S_ISSOCK(a.st_mode) or a.st_uid!=os.geteuid():
            raise IdentityError("CURRENT COMPOSITOR RECEIPT UNAVAILABLE")
        channel=socket.socket(socket.AF_UNIX,socket.SOCK_STREAM)
        channel.settimeout(3)
        try:
            channel.connect(value)
            pid,uid,gid=struct.unpack("3i",channel.getsockopt(socket.SOL_SOCKET,socket.SO_PEERCRED,12))
            if pid<=0 or uid!=os.geteuid():
                raise IdentityError("CURRENT COMPOSITOR PEER CHANGED")
            # Field 22 of proc stat is birth time; parse after the final
            # closing parenthesis (process names can contain spaces/parens).
            raw=Path(f"/proc/{pid}/stat").read_bytes()
            end=raw.rfind(b")")
            birth=int(raw[end+1:].split()[19])
            boot=str(uuid.UUID(Path("/proc/sys/kernel/random/boot_id").read_text().strip()))
            b=path.stat()
            if (a.st_dev,a.st_ino,a.st_uid)!=(b.st_dev,b.st_ino,b.st_uid) or birth<=0:
                raise IdentityError("CURRENT COMPOSITOR PEER CHANGED")
            # Only the opaque fingerprint is persisted; this is a continuity
            # discriminator, not a cryptographic authorization or trust issuer.
            tag=_sha(_json(["timew-sway-peer-v1",boot,pid,birth,uid,gid,a.st_dev,a.st_ino]))
            return channel,tag
        except BaseException:
            channel.close()
            raise
    except (OSError,ValueError,IndexError,TypeError,AttributeError,struct.error) as exc:
        if isinstance(exc,IdentityError):raise
        raise IdentityError("CURRENT COMPOSITOR RECEIPT UNAVAILABLE") from exc


def session_fingerprint():
    channel,tag=_session_socket()
    channel.close()
    return tag


def optional_session(probe):
    if probe is None:return None
    try:
        tag=probe()
        return tag if isinstance(tag,str) and HEX.fullmatch(tag) else None
    except (ValueError,OSError,TypeError):
        return None


def bound_command(command, expected_session):
    """Only the existing ordinary floating placement command set. One
    same-peer socket, one dispatch, bounded response, never retry.
    The caller retains original approval, observation and journal custody.
    """
    if not isinstance(command,str) or not isinstance(expected_session,str) or not HEX.fullmatch(expected_session):
        raise IdentityError("INVALID SAME-SESSION COMMAND")
    m=COMMAND.fullmatch(command)
    if not m or not 1<=int(m.group(1))<=MAX_CON_ID:
        raise IdentityError("INVALID SAME-SESSION COMMAND")
    channel,tag=_session_socket()
    with channel:
        if tag!=expected_session:
            raise IdentityError("COMPOSITOR SESSION CHANGED")
        data=command.encode("ascii")
        channel.sendall(HEADER.pack(b"i3-ipc",len(data),0)+data)
        def exact(n):
            out=bytearray()
            while len(out)<n:
                chunk=channel.recv(n-len(out))
                if not chunk:raise IdentityError("COMPOSITOR RESPONSE LOST")
                out.extend(chunk)
            return bytes(out)
        magic,length,kind=HEADER.unpack(exact(HEADER.size))
        if magic!=b"i3-ipc" or kind!=0 or not 1<=length<=65536:
            raise IdentityError("INVALID COMPOSITOR RESPONSE")
        return SimpleNamespace(returncode=0,stdout=exact(length))


def tree_tokens(tree, keys, session):
    """Extract only the actual mapped lifetime on each tracked con_id.
    Old Sway or missing field produces no token. Any duplicate/invalid
    native lifetime refuses the identity projection (no app-only fallback).
    """
    if not isinstance(session,str) or not HEX.fullmatch(session):
        raise IdentityError("INVALID COMPOSITOR RECEIPT")
    tokens={};seen=set();nodes=0
    def walk(node,depth=0):
        nonlocal nodes
        nodes+=1
        if nodes>MAX_NODES or depth>MAX_DEPTH or not isinstance(node,dict):
            raise IdentityError("INVALID COMPOSITOR IDENTITY TREE")
        cid=node.get("id")
        if type(cid) is int and cid in keys:
            if FIELD in node:
                life=node[FIELD]
                if (not 1<=cid<=MAX_CON_ID or type(life) is not int
                        or not 1<=life<=MAX_LIFETIME or life in seen or cid in tokens):
                    raise IdentityError("AMBIGUOUS COMPOSITOR LIFETIME")
                seen.add(life)
                tokens[cid]=_sha(_json(["timew-window-v1",session,cid,life]))
        for field in ("nodes","floating_nodes"):
            children=node.get(field,[])
            if not isinstance(children,list) or len(children)>MAX_WINDOWS:
                raise IdentityError("INVALID COMPOSITOR IDENTITY TREE")
            for child in children:walk(child,depth+1)
    walk(tree)
    return tokens


def _groups(geometry):
    groups={}
    for row in geometry["windows"]:
        groups.setdefault(row["app_id"],[]).append(row)
    return groups


def eligible(rows):
    return len(rows)>1 and all(r["floating"] and r["fullscreen_mode"]==0 for r in rows)


def make_receipt(geometry, session, tokens_by_key):
    if session is None:return None
    rows=[]
    for app,group in _groups(geometry).items():
        # First ordinary support is complete duplicate floating groups only.
        # No partial auto-restore, tiled conversion or new window creation.
        if not eligible(group) or not all(w["window_key"] in tokens_by_key for w in group):continue
        rows.extend({"window_key":w["window_key"],"app_id":app,
                     "token":tokens_by_key[w["window_key"]]} for w in group)
    if not rows:return None
    return validate_receipt({"kind":KIND,"session":session,"rows":rows},geometry)


def validate_receipt(value, geometry):
    if (not isinstance(value,dict) or set(value)!={"kind","session","rows"} or value["kind"]!=KIND
            or not isinstance(value["session"],str) or not HEX.fullmatch(value["session"])
            or not isinstance(value["rows"],list) or not 2<=len(value["rows"])<=MAX_WINDOWS):
        raise IdentityError("INVALID SAME-SESSION RECEIPT")
    expected={w["window_key"]:w for w in geometry["windows"]}
    groups=_groups(geometry);out=[];keys=set();tokens=set();covered=Counter()
    for row in value["rows"]:
        if not isinstance(row,dict) or set(row)!={"window_key","app_id","token"}:
            raise IdentityError("INVALID SAME-SESSION WINDOW")
        key=row["window_key"];app=row["app_id"];token=row["token"]
        if (not isinstance(key,str) or key not in expected or key in keys
                or not isinstance(app,str) or expected[key]["app_id"]!=app
                or not eligible(groups[app]) or not isinstance(token,str) or not HEX.fullmatch(token)
                or token in tokens):
            raise IdentityError("AMBIGUOUS SAME-SESSION WINDOW")
        keys.add(key);tokens.add(token);covered[app]+=1
        out.append({"window_key":key,"app_id":app,"token":token})
    if any(n!=len(groups[app]) for app,n in covered.items()):
        raise IdentityError("INCOMPLETE SAME-SESSION GROUP")
    clean={"kind":KIND,"session":value["session"],"rows":sorted(out,key=lambda r:r["window_key"])}
    if len(_json(clean))>MAX_RECEIPT_BYTES:raise IdentityError("SAME-SESSION RECEIPT TOO LARGE")
    return clean


def insert_receipt(conn,cid,geometry,receipt,geometry_sha):
    clean=validate_receipt(receipt,geometry)
    raw=_json(clean)
    conn.execute(f"""CREATE TABLE IF NOT EXISTS {TABLE} (
        checkpoint_id TEXT PRIMARY KEY REFERENCES checkpoints(id) ON DELETE RESTRICT,
        geometry_sha256 TEXT NOT NULL, receipt_json TEXT NOT NULL,
        receipt_sha256 TEXT NOT NULL)""")
    conn.execute(f"INSERT INTO {TABLE} VALUES (?,?,?,?)",(cid,geometry_sha,raw.decode(),_sha(raw)))


def load_receipt(checkpoint_id,geometry):
    try:
        if str(uuid.UUID(checkpoint_id))!=checkpoint_id:raise IdentityError("INVALID CHECKPOINT")
        conn=connect(writable=False)
        if conn is None:return None
        try:
            exists=conn.execute("SELECT 1 FROM sqlite_master WHERE type='table' AND name=?",(TABLE,)).fetchone()
            if exists is None:return None
            row=conn.execute(f"SELECT * FROM {TABLE} WHERE checkpoint_id=?",(checkpoint_id,)).fetchone()
            if row is None:return None
            # Caller supplies the independently validated persisted V2 geometry.
            digest=_sha(_json(geometry))
            raw=row["receipt_json"].encode("utf-8")
            if (len(raw)>MAX_RECEIPT_BYTES or row["geometry_sha256"]!=digest
                    or row["receipt_sha256"]!=_sha(raw)):
                raise IdentityError("SAME-SESSION RECEIPT DAMAGED")
            return validate_receipt(json.loads(raw),geometry)
        finally:conn.close()
    except (ValueError,TypeError,KeyError,AttributeError,StoreError,OSError,sqlite3.Error) as exc:
        if isinstance(exc,IdentityError):raise
        raise IdentityError("SAME-SESSION RECEIPT UNAVAILABLE") from exc


def match(row, live_rows, live_tokens):
    matches=[(cid,live_rows[cid]) for cid,token in live_tokens.items()
             if token==row["token"] and cid in live_rows and live_rows[cid]["app_id"]==row["app_id"]]
    if len(matches)!=1:raise IdentityError("SAVED WINDOW LIFETIME NOT PRESENT")
    return matches[0]
