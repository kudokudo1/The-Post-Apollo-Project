"""Typed native InfiniBand saved-profile settings; never activates a link."""
import re
from gi.repository import GLib

class InfinibandRefused(Exception):
    pass

def require(condition, message):
    if not condition: raise InfinibandRefused(message)

def value(g, k, default=None):
    return g[k].unpack() if k in g else default

MAC = re.compile(r"^(?:[0-9a-fA-F]{2}:){19}[0-9a-fA-F]{2}$")
MODES = {"datagram", "connected"}
MTU_MAX = 65520

def canonical_mac(raw):
    if type(raw) is str and MAC.fullmatch(raw):
        return raw.upper()
    if isinstance(raw, (bytes, list, tuple)) and len(raw)==20 and all(type(x) is int and 0<=x<=255 for x in raw):
        return ":".join(f"{x:02X}" for x in raw)
    return ""

def matches(a,b):
    # libnm nm_utils_hwaddr_matches compares the last eight IB bytes
    # (the stable hardware GUID); the first twelve vary by fabric.
    a,b=canonical_mac(a),canonical_mac(b)
    return bool(a and b and a.split(":")[-8:]==b.split(":")[-8:])

def valid_name(name):
    return type(name) is str and bool(re.fullmatch(r"[A-Za-z0-9_.:@-]{1,15}",name))

def summary(settings):
    g=settings.get("infiniband",{})
    c=settings.get("connection",{})
    mac_raw=value(g,"mac-address",[])
    mode=value(g,"transport-mode","datagram") or "datagram"
    mtu=value(g,"mtu",0)
    fields=[]
    if "infiniband" in settings and mode in MODES and type(mtu) is int and 0<=mtu<=MTU_MAX:
        fields=["transportMode","mtu"]
        if value(g,"p-key",-1)==-1 and not value(g,"parent","") and not settings.get("match") and not any(value(c,k,"") for k in ("controller","master","port-type")) and (not mac_raw or canonical_mac(mac_raw)):
            fields.append("interfaceName")
    return {"type":"infiniband","interfaceName":value(c,"interface-name","") or "",
            "macAddress":canonical_mac(mac_raw),"transportMode":mode,"mtu":mtu,
            "partitionKey":value(g,"p-key",-1),"parent":value(g,"parent","") or "",
            "editableFields":fields}

def compatible(row):
    return type(row) is dict and row.get("type")=="infiniband" and row.get("ready") is True and valid_name(row.get("name")) and bool(canonical_mac(row.get("permanentMac","")))

def edit(settings,draft,devices=()):
    info=summary(settings)
    require(type(draft) is dict and bool(draft) and set(draft)<=set(info["editableFields"])|{"devicePath","deviceMac"},"INAPPLICABLE OR ADVANCED INFINIBAND SETTINGS")
    require(not ({"devicePath","deviceMac"}&set(draft)) or "interfaceName" in draft,"DEVICE RECEIPT REQUIRES INTERFACE SELECTION")
    g=settings["infiniband"];c=settings["connection"]
    if "transportMode" in draft:
        require(draft["transportMode"] in MODES,"SELECT DATAGRAM OR CONNECTED TRANSPORT")
        g["transport-mode"]=GLib.Variant("s",draft["transportMode"])
    if "mtu" in draft:
        mtu=draft["mtu"]
        require(type(mtu) is int and 0<=mtu<=MTU_MAX,"MTU MUST BE AUTOMATIC OR 1 THROUGH 65520 BYTES")
        g["mtu"]=GLib.Variant("u",mtu)
    if "interfaceName" in draft:
        target=draft["interfaceName"]
        require(type(target) is str,"INVALID INFINIBAND DEVICE")
        if not target:
            require(not draft.get("devicePath") and not draft.get("deviceMac"),"INVALID ANY-DEVICE RECEIPT")
            c.pop("interface-name",None);g.pop("mac-address",None)
        else:
            rows=[row for row in devices if compatible(row) and row["name"]==target and row.get("path")==draft.get("devicePath") and row["permanentMac"]==draft.get("deviceMac")]
            require(len(rows)==1,"SELECT AN EXACT COMPATIBLE INFINIBAND DEVICE // REFRESH")
            mac=canonical_mac(rows[0]["permanentMac"])
            # Preserve an existing pin when the same physical GUID changes
            # network prefix, otherwise pin only the explicitly selected device.
            if not matches(info["macAddress"],mac):
                g["mac-address"]=GLib.Variant("ay",bytes.fromhex(mac.replace(":","")))
            c["interface-name"]=GLib.Variant("s",target)

