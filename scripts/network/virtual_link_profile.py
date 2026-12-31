"""Narrow saved virtual-link editing. Native libnm validates final settings."""
import ipaddress,re
from gi.repository import GLib
import ethernet_profile as ethernet
class VirtualLinkRefused(Exception):pass
def require(test,reason):
    if not test:raise VirtualLinkRefused(reason)
def value(group,key,default=None):
    return group[key].unpack() if key in group else default
def ifname(s):return type(s) is str and bool(re.fullmatch(r"[A-Za-z0-9_.-]{1,15}",s)) and s not in {".",".."}
VLAN_PARENTS={"802-3-ethernet","bond","bridge","team","vlan","macsec","dummy","veth","802-11-wireless"}
TUNNEL_PARENTS=VLAN_PARENTS|{"infiniband","ip-tunnel","wireguard","tun","pppoe","gsm","cdma","bluetooth","loopback","ppp","modem"}
KEY_MODES={2,5,8,9,10,11}
V6_MODES={6,7,8,9,11}
MODES={1,2,3,4,5,6,7,8,9}
PARENT_KEYS={"parent","parentPath","parentKind","parentVersion"}
def validate_parent(settings,draft,parents,compatible_types,allow_empty=True):
    if "parent" not in draft:
        require(not (set(draft)&(PARENT_KEYS-{"parent"})),"PARENT RECEIPT REQUIRES PARENT")
        return
    c=settings["connection"];kind=value(c,"type");group=settings.get(kind,{})
    want=draft["parent"];old=value(group,"parent","") or ""
    require(type(want) is str and (allow_empty or bool(want)),"INVALID PARENT")
    if not want or want==old:return
    require(want not in {value(c,"uuid",""),value(c,"interface-name","")},"PARENT CANNOT BE THIS PROFILE OR INTERFACE")
    all_matching=[r for r in parents if r.get("id")==want and r.get("nativeType") in compatible_types]
    match=[r for r in all_matching if r.get("path")==draft.get("parentPath") and r.get("kind")==draft.get("parentKind") and r.get("version","")==draft.get("parentVersion","")]
    require(len(all_matching)==1 and len(match)==1,"SELECT EXACT CURRENT COMPATIBLE PARENT")
def summary(settings):
    c=settings.get("connection",{});kind=value(c,"type");g=settings.get(kind,{})
    if kind not in {"ip-tunnel","vlan"}:return {"applicable":False}
    iface=value(c,"interface-name","") or "";parent=value(g,"parent","") or ""
    fields=["interfaceName","parent"] if not settings.get("match") and not value(c,"controller","") and not value(c,"master","") else []
    if kind=="ip-tunnel":
        return {"applicable":True,"interfaceName":iface,"parent":parent,"mode":value(g,"mode",0),"local":value(g,"local","") or "","remote":value(g,"remote","") or "",
                "inputKey":value(g,"input-key","") or "","outputKey":value(g,"output-key","") or "","mtu":value(g,"mtu",0),
                "editableFields":fields+["mode","local","remote","inputKey","outputKey","mtu"]}
    e=settings.get("802-3-ethernet",{});clone=ethernet.clone_value(e)
    return {"applicable":True,"interfaceName":iface,"parent":parent,"id":value(g,"id",0),"flags":value(g,"flags",0),"protocol":value(g,"protocol","802.1Q") or "802.1Q","clonedMac":clone,"mtu":value(e,"mtu",0),
            "editableFields":fields+["id","mtu","flags"]+(["clonedMac"] if clone is not None else [])}
def integer(v,lo,hi):return type(v) is int and lo<=v<=hi
def string_prop(g,key,v):
    if v:g[key]=GLib.Variant("s",v)
    else:g.pop(key,None)
def edit(settings,draft,parents=()):
    info=summary(settings);c=settings["connection"];kind=value(c,"type");g=settings.get(kind,{})
    require(info["applicable"] and kind in settings and isinstance(draft,dict) and bool(draft),"VIRTUAL LINK PROFILE REQUIRED")
    require(set(draft)<=set(info["editableFields"])|(PARENT_KEYS-{"parent"}) and bool(set(draft)&set(info["editableFields"])),"INAPPLICABLE LINK FIELD")
    validate_parent(settings,draft,parents,VLAN_PARENTS if kind=="vlan" else TUNNEL_PARENTS)
    if "interfaceName" in draft:
        target=draft["interfaceName"];require(type(target) is str and (not target or ifname(target)),"INVALID INTERFACE NAME")
        string_prop(c,"interface-name",target)
    if "parent" in draft:
        require(not draft["parent"] or draft["parent"]!=value(c,"interface-name",""),"PARENT CANNOT BE THIS INTERFACE")
        string_prop(g,"parent",draft["parent"])
    if kind=="ip-tunnel":
        mode=draft.get("mode",info["mode"]);require(integer(mode,1,11) and (mode in MODES or mode==info["mode"]),"UNSUPPORTED TUNNEL MODE")
        if "mode" in draft:g["mode"]=GLib.Variant("u",mode)
        family=6 if mode in V6_MODES else 4
        for field in ("local","remote"):
            text=draft.get(field,info[field])
            require(type(text) is str and (bool(text) or field=="local"),"REMOTE IP REQUIRED")
            if text:
                try:addr=ipaddress.ip_address(text)
                except ValueError:raise VirtualLinkRefused("INVALID TUNNEL ENDPOINT")
                require(addr.version==family,"TUNNEL ENDPOINT DOES NOT MATCH MODE IP FAMILY")
                if field in draft:string_prop(g,field,str(addr))
            elif field in draft:string_prop(g,field,"")
        for field,key in (("inputKey","input-key"),("outputKey","output-key")):
            text=draft.get(field,info[field]);require(type(text) is str and (not text or (mode in KEY_MODES and bool(re.fullmatch(r"\d{1,10}",text)) and int(text)<=4294967295)),"TUNNEL KEYS REQUIRE GRE/VTI MODE AND UNSIGNED DECIMAL KEY")
            if field in draft:string_prop(g,key,text)
        if "mtu" in draft:
            require(integer(draft["mtu"],0,65535),"INVALID MTU")
            g["mtu"]=GLib.Variant("u",draft["mtu"])
    else:
        if "id" in draft:
            require(integer(draft["id"],0,4094),"VLAN ID MUST BE 0 THROUGH 4094")
            g["id"]=GLib.Variant("u",draft["id"])
        if "flags" in draft:
            flags=draft["flags"];require(integer(flags,0,4294967295) and flags&~15==info["flags"]&~15,"UNKNOWN VLAN FLAGS MUST BE PRESERVED")
            g["flags"]=GLib.Variant("u",flags)
        if "mtu" in draft:
            require(integer(draft["mtu"],0,65535),"INVALID MTU")
            settings.setdefault("802-3-ethernet",{})["mtu"]=GLib.Variant("u",draft["mtu"])
        if "clonedMac" in draft:
            target=draft["clonedMac"];require(type(target) is str and (target=="" or target in ethernet.CLONE_POLICIES or ethernet.canonical_mac(target,True)),"INVALID CLONED MAC")
            e=settings.setdefault("802-3-ethernet",{});e.pop("cloned-mac-address",None)
            string_prop(e,"assigned-mac-address",ethernet.canonical_mac(target,True) or target)
