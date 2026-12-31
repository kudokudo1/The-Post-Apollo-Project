"""Typed WireGuard Gear settings. No GetSecrets, activation or key readback."""
import base64
import ipaddress
import re
from gi.repository import GLib

class WireGuardRefused(Exception):
    pass

def require(ok,message):
    if not ok: raise WireGuardRefused(message)

def value(group,key,default=None):
    return group[key].unpack() if key in group else default

def key_valid(v):
    try:
        return type(v) is str and len(v)==44 and base64.b64encode(base64.b64decode(v,validate=True)).decode()==v and len(base64.b64decode(v))==32 and any(base64.b64decode(v))
    except (ValueError,TypeError):
        return False

def uint(v,maximum):
    return type(v) is int and 0<=v<=maximum

def peer_rows(group):
    raw=group.get("peers")
    if raw is None:return []
    require(raw.get_type_string()=="aa{sv}" and raw.n_children()<=64,"UNSUPPORTED WIREGUARD PEER FORMAT")
    result=[]
    for i in range(raw.n_children()):
        row=raw.get_child_value(i)
        fields={}
        for j in range(row.n_children()):
            pair=row.get_child_value(j)
            name=pair.get_child_value(0).get_string()
            require(name not in fields,"DUPLICATE WIREGUARD PEER FIELD")
            fields[name]=pair.get_child_value(1).get_variant()
        result.append(fields)
    return result

def peer_summary(g):
    flags=value(g,"preshared-key-flags",4)
    return {"publicKey":value(g,"public-key",""),"allowedIps":value(g,"allowed-ips",[]),
            "endpoint":value(g,"endpoint",""),"keepalive":value(g,"persistent-keepalive",0),
            "presharedKeyFlags":flags,"presharedKeyEditable":flags in (0,4)}

def summary(settings):
    if value(settings.get("connection",{}),"type")!="wireguard":return {"type":"wireguard","applicable":False}
    g=settings.get("wireguard",{})
    c=settings["connection"]
    try:
        peers=[peer_summary(row) for row in peer_rows(g)]
        keys=[row["publicKey"] for row in peers]
        supported=("wireguard" in settings and all(key_valid(k) for k in keys)
                   and len(set(keys))==len(keys) and all(uint(row["presharedKeyFlags"],7) for row in peers))
    except WireGuardRefused:
        peers=[];supported=False
    flags=value(g,"private-key-flags",0)
    return {"type":"wireguard","applicable":supported,"interfaceName":value(c,"interface-name",""),
            "listenPort":value(g,"listen-port",0),"fwmark":value(g,"fwmark",0),"mtu":value(g,"mtu",0),
            "peerRoutes":value(g,"peer-routes",True),"privateKeyFlags":flags,
            "privateKeyEditable":supported and flags==0,"peers":peers}

def omit_secrets(settings):
    g=settings.get("wireguard")
    if not g:return
    g.pop("private-key",None)
    if "peers" in g:
        g["peers"]=GLib.Variant("aa{sv}",[{k:v for k,v in row.items() if k!="preshared-key"} for row in peer_rows(g)])

def has_replacement(draft):
    return type(draft) is dict and ("privateKey" in draft or (type(draft.get("peers")) is list
        and any(type(row) is dict and "presharedKey" in row for row in draft["peers"])))

def _allowed_ips(rows):
    require(type(rows) is list and len(rows)<=128,"INVALID WIREGUARD ALLOWED IPS")
    try:
        normal=[str(ipaddress.ip_network(v,strict=False)) for v in rows if type(v) is str and "/" in v]
        require(len(normal)==len(rows) and len(set(normal))==len(normal),"INVALID OR DUPLICATE WIREGUARD ALLOWED IPS")
        return normal
    except ValueError: raise WireGuardRefused("INVALID WIREGUARD ALLOWED IPS")

def edit(settings,draft):
    info=summary(settings)
    require(info["applicable"] and type(draft) is dict and bool(draft)
        and set(draft)<={"interfaceName","privateKey","listenPort","fwmark","mtu","peerRoutes","peers"},
        "INVALID WIREGUARD DRAFT")
    g=settings["wireguard"];c=settings["connection"]
    replacements=has_replacement(draft)
    old=peer_rows(g);by_key={value(row,"public-key"):row for row in old}
    if "interfaceName" in draft:
        name=draft["interfaceName"]
        require(type(name) is str and bool(re.fullmatch(r"[A-Za-z0-9_.-]{1,15}",name)) and name not in (".",".."),"INVALID WIREGUARD INTERFACE")
        c["interface-name"]=GLib.Variant("s",name)
    for field,wire,maxval in (("listenPort","listen-port",65535),("fwmark","fwmark",4294967295),("mtu","mtu",65535)):
        if field in draft:
            require(uint(draft[field],maxval),"INVALID WIREGUARD NUMERIC FIELD")
            g[wire]=GLib.Variant("u",draft[field])
    if "peerRoutes" in draft:
        require(type(draft["peerRoutes"]) is bool,"INVALID PEER ROUTES FLAG")
        g["peer-routes"]=GLib.Variant("b",draft["peerRoutes"])
    # Existing secrets must never be loaded, copied, or echoed. On an ordinary
    # Update2 with no supplied secrets NM merges its current secret custody.
    g.pop("private-key",None)
    if "privateKey" in draft:
        require(info["privateKeyEditable"] and key_valid(draft["privateKey"]),"INVALID OR EXTERNALLY MANAGED WIREGUARD PRIVATE KEY")
        g["private-key"]=GLib.Variant("s",draft["privateKey"])
    result=[];seen=set();used=set()
    if "peers" in draft:
        rows=draft["peers"];require(type(rows) is list and len(rows)<=64,"TOO MANY WIREGUARD PEERS")
        for row in rows:
            required={"originalKey","publicKey","allowedIps","endpoint","keepalive"}
            require(type(row) is dict and required<=set(row)<=required|{"presharedKey"},"INVALID WIREGUARD PEER DRAFT")
            original=row["originalKey"];key=row["publicKey"]
            require(type(original) is str and (original=="" or original in by_key and original not in used) and key_valid(key) and key not in seen,"DUPLICATE OR CHANGED WIREGUARD PEER IDENTITY")
            require(original==key or key not in by_key,"WIREGUARD PEER IDENTITY ALREADY EXISTS")
            if original:used.add(original)
            seen.add(key)
            native=dict(by_key.get(original,{}));native.pop("preshared-key",None)
            flags=value(native,"preshared-key-flags",4)
            require(original=="" or original==key or flags==4 or "presharedKey" in row,"CHANGING PEER IDENTITY REQUIRES EXPLICIT KEY REPLACEMENT OR REMOVE/ADD")
            endpoint=row["endpoint"]
            require(type(endpoint) is str and len(endpoint)<=512 and (not endpoint or (":" in endpoint and not any(x.isspace() or ord(x)<32 for x in endpoint))),"INVALID WIREGUARD ENDPOINT")
            require(uint(row["keepalive"],65535),"INVALID WIREGUARD KEEPALIVE")
            native["public-key"]=GLib.Variant("s",key)
            native["allowed-ips"]=GLib.Variant("as",_allowed_ips(row["allowedIps"]))
            native["persistent-keepalive"]=GLib.Variant("u",row["keepalive"])
            if endpoint:native["endpoint"]=GLib.Variant("s",endpoint)
            else:native.pop("endpoint",None)
            if "presharedKey" in row:
                require(flags in (0,4) and key_valid(row["presharedKey"]),"INVALID OR EXTERNALLY MANAGED WIREGUARD PRESHARED KEY")
                native["preshared-key"]=GLib.Variant("s",row["presharedKey"])
                native["preshared-key-flags"]=GLib.Variant("u",0)
            result.append(native)
    else:
        result=[{k:v for k,v in row.items() if k!="preshared-key"} for row in old]
    if replacements:
        # NetworkManager Update2 merges current secrets ONLY when the entire
        # incoming connection contains no secrets (nm-settings-connection.c).
        # With replacement credentials, require complete relevant secret
        # coverage, never accidentally erase unobserved PSKs/private key.
        require(set(settings)<={"connection","wireguard","ipv4","ipv6","proxy","user","tc","match","link","ethtool"},
                "WIREGUARD SECRET REPLACEMENT WITH UNKNOWN SETTINGS REFUSED")
        require("private-key" in g or info["privateKeyFlags"]==4,
                "REPLACE PRIVATE KEY TOO // UNREAD STORED KEY PRESERVED")
        require(all(value(row,"preshared-key-flags",4)==4 or "preshared-key" in row for row in result),
                "REPLACE ALL REQUIRED PEER KEYS TOGETHER // UNREAD KEYS PRESERVED")
    if "peers" in draft or "peers" in g:g["peers"]=GLib.Variant("aa{sv}",result)
