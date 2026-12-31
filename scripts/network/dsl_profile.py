"""PPPoE saved profile editor. No activation, credential retrieval or output."""
import re
import unicodedata
from gi.repository import GLib
class DslRefused(Exception):pass
def require(test,reason):
    if not test:raise DslRefused(reason)
def value(group,key,default=None):
    return group[key].unpack() if key in group else default
def ifname(value):
    return type(value) is str and bool(re.fullmatch(r"[A-Za-z0-9_.-]{1,15}",value)) and value not in {".",".."}
def safe_text(s,maxlen,allow_empty=True):
    return type(s) is str and (allow_empty or bool(s.strip())) and len(s.encode("utf-8"))<=maxlen and not any(unicodedata.category(ch) in {"Cc","Cf"} for ch in s)
def applicable(settings):
    return value(settings.get("connection",{}),"type")=="pppoe" and "pppoe" in settings
def summary(settings):
    if not applicable(settings):return {"applicable":False}
    group=settings["pppoe"];c=settings["connection"]
    parent=value(group,"parent","") or "";interface=value(c,"interface-name","") or ""
    flags=value(group,"password-flags",0)
    return {"applicable":True,"parent":parent,"interfaceName":interface,"username":value(group,"username","") or "","service":value(group,"service","") or "",
            "parentEditable":not settings.get("match") and (not parent or ifname(parent)),
            "interfaceEditable":not settings.get("match") and (not interface or ifname(interface)),
            "passwordEditable":flags==0, "passwordFlags":flags}
def edit(settings,draft,devices=()):
    require(applicable(settings),"PPPOE PROFILE REQUIRED")
    require(isinstance(draft,dict) and bool(draft) and set(draft)<={"parent","parentPath","interfaceName","username","service","password"} and any(k!="parentPath" for k in draft),"INVALID DSL DRAFT")
    require("parentPath" not in draft or "parent" in draft,"PARENT RECEIPT REQUIRES PARENT")
    group=settings["pppoe"];c=settings["connection"];before=summary(settings)
    if "parent" in draft:
        parent=draft["parent"]
        require(before["parentEditable"] and type(parent) is str and (not parent or ifname(parent)),"INVALID PPPoE PARENT")
        if parent and parent!=before["parent"]:
            matches=[r for r in devices if r.get("ready") is True and r.get("name")==parent and r.get("path")==draft.get("parentPath")]
            require(len(matches)==1,"SELECT AN EXACT OBSERVED MANAGED ETHERNET DEVICE")
        if parent:group["parent"]=GLib.Variant("s",parent)
        else:group.pop("parent",None)
    if "interfaceName" in draft:
        target=draft["interfaceName"]
        require(before["interfaceEditable"] and type(target) is str and (not target or ifname(target)),"INVALID PPP INTERFACE NAME")
        if target:c["interface-name"]=GLib.Variant("s",target)
        else:c.pop("interface-name",None)
    for field in ("username","service"):
        if field in draft:
            text=draft[field];require(safe_text(text,512,field=="service"),"INVALID DSL IDENTITY/SERVICE")
            if text:group[field]=GLib.Variant("s",text)
            else:group.pop(field,None)
    if "password" in draft:
        require(before["passwordEditable"] and safe_text(draft["password"],1024,False),"SYSTEM-SAVED PPPoE PASSWORD REQUIRED")
        group["password"]=GLib.Variant("s",draft["password"])
PPP_BOOLEAN={"noauth":True,**{x:False for x in ("refuse-eap","refuse-pap","refuse-chap","refuse-mschap","refuse-mschapv2","nobsdcomp","nodeflate","no-vj-comp","require-mppe","require-mppe-128","mppe-stateful")}}
PPP_UINT={"mru":16384,"mtu":65535,"lcp-echo-failure":4294967295,"lcp-echo-interval":4294967295}
def ppp_summary(settings):
    if not applicable(settings):return {"applicable":False}
    g=settings.get("ppp",{})
    return {"applicable":True,"fields":{**{k:value(g,k,d) for k,d in PPP_BOOLEAN.items()},**{k:value(g,k,0) for k in PPP_UINT}}}
def edit_ppp(settings,draft):
    require(applicable(settings),"PPPOE PROFILE REQUIRED")
    require(isinstance(draft,dict) and bool(draft) and set(draft)<=PPP_BOOLEAN.keys()|PPP_UINT.keys(),"INVALID PPP DRAFT")
    g=settings.setdefault("ppp",{})
    for k,v in draft.items():
        if k in PPP_BOOLEAN:
            require(type(v) is bool,"INVALID PPP CHECKBOX")
            g[k]=GLib.Variant("b",v)
        else:
            require(type(v) is int and 0<=v<=PPP_UINT[k] and (k!="mru" or v==0 or v>=128),"INVALID PPP NUMERIC VALUE")
            g[k]=GLib.Variant("u",v)
    require(not value(g,"lcp-echo-failure",0) or value(g,"lcp-echo-interval",0)>0,"LCP FAILURE NEEDS ECHO INTERVAL")
    require(not value(g,"require-mppe-128",False) or value(g,"require-mppe",False),"128-BIT MPPE NEEDS MPPE")
