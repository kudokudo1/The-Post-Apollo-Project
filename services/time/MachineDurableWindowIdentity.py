"""Optional ordinary geometry continuity from SwayPX's admitted native Brave owner.

No browser content, session bearer, profile path, tab or process data stored.
The current compositor must independently establish the same complete opaque
group; no historical token grants placement authority.
"""
from MachineSameSessionWindowIdentity import (
    IdentityError, HEX, MAX_WINDOWS, MAX_NODES, MAX_DEPTH, MAX_RECEIPT_BYTES,
    _sha, _json, _groups, eligible, validate_receipt as validate_same, KIND as SAME_KIND)
from MachineCheckpointStore import connect, StoreError
import json, re, sqlite3, uuid

KIND="machine-ordinary-durable-window-v1"
TABLE="machine_checkpoint_durable_window_v1"
FIELD="post_apollo_durable_window_identity"
APP="brave-browser"
RAW=re.compile(r"[0-9a-f]{32}\Z")
_SENTINEL="0"*64

def tree_tokens(tree,keys):
    tokens={};seen=set();nodes=0
    def walk(node,depth=0):
        nonlocal nodes
        nodes+=1
        if nodes>MAX_NODES or depth>MAX_DEPTH or not isinstance(node,dict):
            raise IdentityError("INVALID DURABLE IDENTITY TREE")
        cid=node.get("id")
        if FIELD in node:
            raw=node[FIELD]
            if (node.get("app_id")!=APP or node.get("shell")!="xdg_shell"
                    or type(cid) is not int or cid not in keys
                    or not isinstance(raw,str) or not RAW.fullmatch(raw)
                    or raw in seen or cid in tokens):
                raise IdentityError("AMBIGUOUS DURABLE WINDOW IDENTITY")
            seen.add(raw)
            tokens[cid]=_sha(_json([KIND,APP,raw]))
        for field in ("nodes","floating_nodes"):
            children=node.get(field,[])
            if not isinstance(children,list) or len(children)>MAX_WINDOWS:
                raise IdentityError("INVALID DURABLE IDENTITY TREE")
            for child in children:walk(child,depth+1)
    walk(tree)
    return tokens

def make_receipt(geometry,tokens_by_key):
    group=_groups(geometry).get(APP,[])
    if not eligible(group) or not all(w["window_key"] in tokens_by_key for w in group):return None
    return validate_receipt({"kind":KIND,"rows":[
        {"window_key":w["window_key"],"app_id":APP,"token":tokens_by_key[w["window_key"]]}
        for w in group]},geometry)

def validate_receipt(value,geometry):
    if not isinstance(value,dict) or set(value)!={"kind","rows"} or value["kind"]!=KIND:
        raise IdentityError("INVALID DURABLE RECEIPT")
    checked=validate_same({"kind":SAME_KIND,"session":_SENTINEL,"rows":value["rows"]},geometry)
    if any(row["app_id"]!=APP for row in checked["rows"]):
        raise IdentityError("UNSUPPORTED DURABLE WINDOW OWNER")
    return {"kind":KIND,"rows":checked["rows"]}

def insert_receipt(conn,cid,geometry,receipt,geometry_sha):
    raw=_json(validate_receipt(receipt,geometry))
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
            if not conn.execute("SELECT 1 FROM sqlite_master WHERE type='table' AND name=?",(TABLE,)).fetchone():return None
            row=conn.execute(f"SELECT * FROM {TABLE} WHERE checkpoint_id=?",(checkpoint_id,)).fetchone()
            if row is None:return None
            raw=row["receipt_json"].encode("utf-8")
            if (len(raw)>MAX_RECEIPT_BYTES or row["geometry_sha256"]!=_sha(_json(geometry))
                    or row["receipt_sha256"]!=_sha(raw)):
                raise IdentityError("DURABLE RECEIPT DAMAGED")
            return validate_receipt(json.loads(raw),geometry)
        finally:conn.close()
    except (ValueError,TypeError,KeyError,AttributeError,StoreError,OSError,sqlite3.Error) as exc:
        if isinstance(exc,IdentityError):raise
        raise IdentityError("DURABLE RECEIPT UNAVAILABLE") from exc

def require_group(receipt,rows,tokens):
    live={cid for cid,row in rows.items() if row["app_id"]==APP}
    if live!=set(tokens) or len(live)!=len(receipt["rows"]) or set(tokens.values())!={r["token"] for r in receipt["rows"]}:
        raise IdentityError("DURABLE WINDOW GROUP CHANGED OR INCOMPLETE")
