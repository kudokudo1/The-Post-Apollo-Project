"""Versioned NetworkManager bridge settings; no device activation."""
import re
from gi.repository import GLib, NM

class BridgeRefused(Exception): pass

def require(condition, message):
    if not condition: raise BridgeRefused(message)

def value(group,key,default=None):return group[key].unpack() if key in group else default

def valid_interface(name):
    return isinstance(name,str) and bool(re.fullmatch(r"[A-Za-z0-9_.:@-]{1,15}",name)) and NM.utils_is_valid_iface_name(name)

# Derive actual native GParamSpec ranges/defaults; verify() below also checks
# protocol-specific reserved masks and STP timing relationships.
FIELDS={"ageingTime":"ageing-time","multicastSnooping":"multicast-snooping","stp":"stp","priority":"priority","forwardDelay":"forward-delay","helloTime":"hello-time","maxAge":"max-age","groupForwardMask":"group-forward-mask"}
SPECS={p.name:p for p in NM.SettingBridge.new().list_properties()}
STP={"priority","forwardDelay","helloTime","maxAge"}

def summary(settings):
    c,g=settings.get("connection",{}),settings.get("bridge",{})
    fields={key:value(g,name,SPECS[name].default_value) for key,name in FIELDS.items()}
    ranges={key:[SPECS[name].minimum,SPECS[name].maximum] for key,name in FIELDS.items() if hasattr(SPECS[name],"minimum")}
    return {"type":"bridge","interfaceName":value(c,"interface-name","") or "",**fields,"ranges":ranges,"editableFields":["interfaceName",*FIELDS] if "bridge" in settings else []}

def edit(settings,draft):
    info=summary(settings)
    require(type(draft) is dict and bool(draft) and set(draft)<=set(info["editableFields"]),"INAPPLICABLE BRIDGE SETTINGS")
    c,g=settings["connection"],settings["bridge"]
    if "interfaceName" in draft:
        name=draft["interfaceName"]
        require(valid_interface(name),"BRIDGE INTERFACE NAME MUST BE 1 THROUGH 15 VALID CHARACTERS")
        c["interface-name"]=GLib.Variant("s",name)
        # Legacy serialized bridge interface alias is kept coherent if present.
        if "interface-name" in g:g["interface-name"]=GLib.Variant("s",name)
    for key,name in FIELDS.items():
        if key not in draft:continue
        val=draft[key];spec=SPECS[name]
        if isinstance(spec.default_value,bool):
            require(type(val) is bool,"INVALID BRIDGE SWITCH")
            g[name]=GLib.Variant("b",val)
        else:
            require(type(val) is int and spec.minimum<=val<=spec.maximum,"INVALID BRIDGE NUMERIC SETTING")
            # 0 is the NM auto/default sentinel for STP timing; nonzero
            # protocol floors are enforced by native libnm verify().
            g[name]=GLib.Variant("u",val)
