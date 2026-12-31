"""Native Ethernet saved-profile policy. No network, activation or secret output."""
import re
from gi.repository import GLib

WOL_DEFAULT = 1
WOL_IGNORE = 32768
WOL_FLAGS = 2 | 4 | 8 | 16 | 32 | 64
WOL_MAGIC = 64
MAC = re.compile(r"^[0-9A-Fa-f]{2}(?::[0-9A-Fa-f]{2}){5}$")
CLONE_POLICIES = {"", "preserve", "permanent", "random", "stable"}

class EthernetRefused(Exception):
    pass

def require(test, reason):
    if not test:
        raise EthernetRefused(reason)

def value(group, key, default=None):
    return group[key].unpack() if key in group else default

def mac_bytes(raw):
    if isinstance(raw, (bytes,list,tuple)) and len(raw)==6 and all(type(b) is int and 0<=b<=255 for b in raw):
        return ":".join("%02X"%v for v in raw)
    return ""

def canonical_mac(raw, unicast=False):
    if type(raw) is not str or not MAC.fullmatch(raw): return None
    result=raw.upper()
    if unicast and (int(result[:2],16)&1 or result=="00:00:00:00:00:00"):return None
    return result

def clone_value(group):
    current=value(group,"assigned-mac-address",None)
    if current is None:current=mac_bytes(value(group,"cloned-mac-address",[]))
    if type(current) is str and current in CLONE_POLICIES:return current
    return canonical_mac(current,True)

def valid_wol(flags):
    return type(flags) is int and (flags in (WOL_DEFAULT,WOL_IGNORE) or 0<=flags<=WOL_FLAGS and flags&~WOL_FLAGS==0)

def valid_negotiation(speed,duplex):
    return type(speed) is int and 0<=speed<=1000000 and duplex in ("","half","full") and bool(speed)==bool(duplex)

def device_editable(settings):
    g=settings.get("802-3-ethernet",{})
    c=settings.get("connection",{})
    # Do not reinterpret advanced matching, port membership or s390 wiring.
    return "802-3-ethernet" in settings and not settings.get("match") and not value(c,"controller","") and not value(c,"master","") and not value(c,"port-type","") and not value(g,"s390-subchannels",[])

def raw_wake_password(settings):
    return value(settings.get("802-3-ethernet",{}),"wake-on-lan-password","") or ""

def summary(settings):
    g=settings.get("802-3-ethernet",{})
    c=settings.get("connection",{})
    cloned=clone_value(g)
    flags=value(g,"wake-on-lan",WOL_DEFAULT)
    pwd=raw_wake_password(settings)
    fields=["mtu","autoNegotiate","speed","duplex"] if "802-3-ethernet" in settings else []
    if device_editable(settings):fields.append("interfaceName")
    if "802-3-ethernet" in settings and cloned is not None:fields.append("clonedMac")
    if "802-3-ethernet" in settings and valid_wol(flags):fields.extend(("wakeOnLan","wakePassword"))
    deny=value(g,"mac-address-denylist",value(g,"mac-address-blacklist",[]))
    return {"type":"ethernet","interfaceName":value(c,"interface-name","") or "",
        "mtu":value(g,"mtu",0),"autoNegotiate":value(g,"auto-negotiate",False),"speed":value(g,"speed",0),
        "duplex":value(g,"duplex","") or "","macAddress":mac_bytes(value(g,"mac-address",[])),
        "deviceDenyMacs":[m for m in (canonical_mac(x,True) for x in deny) if m][:64],
        "clonedMac":cloned if cloned is not None else "", "clonedMacEditable":cloned is not None,
        "wakeOnLan":flags,"wakePasswordConfigured":bool(pwd),"editableFields":fields}

def compatible(info,row):
    if type(row) is not dict or row.get("ready") is not True:return False
    name=row.get("name","")
    if type(name) is not str or not re.fullmatch(r"[A-Za-z0-9_.:@-]{1,15}",name):return False
    permanent=canonical_mac(row.get("permanentMac",""),True)
    if info["macAddress"] and permanent!=info["macAddress"]:return False
    if info["deviceDenyMacs"] and (not permanent or permanent in info["deviceDenyMacs"]):return False
    return True

def edit(settings,draft,devices=()):
    info=summary(settings)
    require(isinstance(draft,dict) and bool(draft) and set(draft)<=set(info["editableFields"])|{"devicePath","deviceMac"},"INAPPLICABLE OR ADVANCED ETHERNET SETTINGS")
    g=settings["802-3-ethernet"];c=settings["connection"]
    require(not ({"devicePath","deviceMac"}&set(draft)) or "interfaceName" in draft,"DEVICE RECEIPT REQUIRES INTERFACE SELECTION")
    if "interfaceName" in draft:
        target=draft["interfaceName"]
        require(type(target) is str and (not target or target==info["interfaceName"] or
            sum(row.get("name")==target and row.get("path")==draft.get("devicePath") and row.get("permanentMac","")==draft.get("deviceMac") and compatible(info,row) for row in devices if isinstance(row,dict))==1),
            "SELECT AN EXACT COMPATIBLE MANAGED ETHERNET DEVICE // REFRESH")
        if target:c["interface-name"]=GLib.Variant("s",target)
        else:c.pop("interface-name",None)
    if "clonedMac" in draft:
        val=draft["clonedMac"]
        require(type(val) is str,"INVALID CLONED MAC")
        clone=val if val in CLONE_POLICIES else canonical_mac(val,True)
        require(clone is not None,"CLONED MAC MUST BE A POLICY OR UNICAST MAC")
        g.pop("cloned-mac-address",None)
        if clone:g["assigned-mac-address"]=GLib.Variant("s",clone)
        else:g.pop("assigned-mac-address",None)
    if "mtu" in draft:
        mtu=draft["mtu"];require(type(mtu) is int and (mtu==0 or 68<=mtu<=65535),"MTU MUST BE AUTOMATIC OR 68 THROUGH 65535")
        g["mtu"]=GLib.Variant("u",mtu)
    if any(k in draft for k in ("autoNegotiate","speed","duplex")):
        auto=draft.get("autoNegotiate",info["autoNegotiate"]);speed=draft.get("speed",info["speed"]);duplex=draft.get("duplex",info["duplex"])
        require(type(auto) is bool and valid_negotiation(speed,duplex),"SET SPEED AND DUPLEX TOGETHER OR LEAVE BOTH AUTOMATIC")
        if "autoNegotiate" in draft:g["auto-negotiate"]=GLib.Variant("b",auto)
        if "speed" in draft:g["speed"]=GLib.Variant("u",speed)
        if "duplex" in draft:
            if duplex:g["duplex"]=GLib.Variant("s",duplex)
            else:g.pop("duplex",None)
    if "wakeOnLan" in draft or "wakePassword" in draft:
        flags=draft.get("wakeOnLan",info["wakeOnLan"])
        require(valid_wol(flags),"DEFAULT AND IGNORE ARE EXCLUSIVE WAKE-ON-LAN FLAGS")
        password=draft.get("wakePassword",raw_wake_password(settings))
        require(type(password) is str and (not password or canonical_mac(password) is not None),"WAKE PASSWORD MUST BE SIX HEX BYTES")
        require(not password or flags&WOL_MAGIC and flags not in (WOL_DEFAULT,WOL_IGNORE),"CLEAR WAKE PASSWORD BEFORE DISABLING MAGIC")
        if "wakeOnLan" in draft:g["wake-on-lan"]=GLib.Variant("u",flags)
        if "wakePassword" in draft:
            if password:g["wake-on-lan-password"]=GLib.Variant("s",canonical_mac(password))
            else:g.pop("wake-on-lan-password",None)
