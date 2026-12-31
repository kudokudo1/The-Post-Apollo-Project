"""Fresh saved profile construction. No service calls or activation in this module."""
import mobile_profile
import uuid
import re
from gi.repository import GLib

class CreationRefused(Exception):
    pass

def require(test, message):
    if not test:raise CreationRefused(message)

# This registry represents real typed builders, not rail decoration.
# More types are added only with their real Gear and validation owner.
BUILDERS={"infiniband":("infiniband","InfiniBand",""),
          "dsl":("pppoe","DSL",""),
          "bond":("bond","Bond","bond"),
          "bridge":("bridge","Bridge","bridge"),
          "team":("team","Team","team"),
          "ip-tunnel":("ip-tunnel","IP Tunnel","tun"),
          "vlan":("vlan","VLAN","vlan"),
          "macsec":("macsec","MACsec","macsec"),
          "wireguard":("wireguard","WireGuard","wg"),
          "mobile":("gsm","Mobile Broadband",""),
}

def value(group,key,default=None):
    return group[key].unpack() if key in group else default

def suggested(kind, settings_rows, observed_interfaces):
    require(kind in BUILDERS,"PROFILE CREATION NOT AVAILABLE FOR THIS TYPE")
    _,label,prefix=BUILDERS[kind]
    names={value(row.get("connection",{}),"id","") for row in settings_rows}
    occupied=set(observed_interfaces)|{value(row.get("connection",{}),"interface-name","") for row in settings_rows}
    for i in range(1,1001):
        name=f"{label} {i}"
        if name not in names:break
    else:raise CreationRefused("NO AVAILABLE PROFILE NAME")
    interface=""
    if prefix:
        for i in range(1000):
            interface=f"{prefix}{i}"
            if interface not in occupied:break
        else:raise CreationRefused("NO AVAILABLE INTERFACE NAME")
    return name,interface

def skeleton(kind,name,interface="",technology="gsm"):
    require(kind in BUILDERS,"PROFILE CREATION NOT AVAILABLE FOR THIS TYPE")
    native,_,prefix=BUILDERS[kind]
    require(type(name) is str and bool(name.strip()) and len(name)<=128 and name==name.strip(),"ENTER A PROFILE NAME")
    if kind=="mobile":
        require(technology in {"gsm","cdma"},"SELECT GSM OR CDMA")
        native=technology
    if prefix:
        require(type(interface) is str and re.fullmatch(r"[A-Za-z0-9_.-]{1,15}",interface) and interface not in {".",".."},"ENTER A VALID NEW INTERFACE NAME")
    c={"id":GLib.Variant("s",name),"uuid":GLib.Variant("s",str(uuid.uuid4())),
       "type":GLib.Variant("s",native),"autoconnect":GLib.Variant("b",False)}
    if prefix:c["interface-name"]=GLib.Variant("s",interface)
    doc={"connection":c,native:{},"ipv4":{"method":GLib.Variant("s","auto")},"ipv6":{"method":GLib.Variant("s","auto")}}
    if kind=="infiniband":
        doc[native]={"transport-mode":GLib.Variant("s","datagram"),"mtu":GLib.Variant("u",0)}
    elif kind=="bond":
        doc[native]={"options":GLib.Variant("a{ss}",{"mode":"balance-rr","miimon":"100"})}
    elif kind=="dsl":
        # No invented service identity or password. Required username is
        # validated on the actual new profile draft, not supplied here.
        doc["ppp"]={}
    elif kind=="mobile":
        doc[native]=mobile_profile.initial_group(technology)
    elif kind=="ip-tunnel":
        doc[native]={"mode":GLib.Variant("u",1)}
    elif kind=="vlan":
        doc[native]={"id":GLib.Variant("u",0),"flags":GLib.Variant("u",1)}
    elif kind=="macsec":
        doc[native]={"mode":GLib.Variant("i",0),"validation":GLib.Variant("i",2),"port":GLib.Variant("u",1),"encrypt":GLib.Variant("b",True)}
    elif kind=="wireguard":
        # WireGuard has no DHCP autoconfiguration; explicit IP configuration
        # remains available in the ordinary IPv4/IPv6 Gear pages.
        doc["ipv4"]={"method":GLib.Variant("s","disabled")}
        doc["ipv6"]={"method":GLib.Variant("s","disabled")}
    return doc

def prepare(kind, settings_rows, observed_interfaces):
    name,interface=suggested(kind,settings_rows,observed_interfaces)
    return skeleton(kind,name,interface)

def from_draft(kind,draft,settings_rows,observed_interfaces):
    require(kind in BUILDERS,"PROFILE CREATION NOT AVAILABLE FOR THIS TYPE")
    require(type(draft) is dict and draft.get("autoconnect") is False and type(draft.get("name")) is str,"NEW PROFILE MUST REMAIN INACTIVE AND AUTOCONNECT OFF")
    name=draft["name"];native,_,prefix=BUILDERS[kind]
    mobile=draft.get("mobile",{})
    technology=mobile.get("technology","gsm") if type(mobile) is dict else "gsm"
    native=technology if kind=="mobile" else native
    require(not any(value(r.get("connection",{}),"id")==name and value(r.get("connection",{}),"type")==native for r in settings_rows),"PROFILE NAME ALREADY EXISTS // CHOOSE ANOTHER")
    link=draft.get("macsec",{}) if kind=="macsec" else draft.get("link",{})
    interface=link.get("interfaceName","") if isinstance(link,dict) else ""
    if prefix:
        occupied=set(observed_interfaces)|{value(r.get("connection",{}),"interface-name","") for r in settings_rows}
        require(interface not in occupied,"INTERFACE NAME ALREADY IN USE // CHOOSE ANOTHER")
    if kind=="ip-tunnel":require(type(link) is dict and bool(link.get("remote")),"ENTER TUNNEL REMOTE IP")
    if kind in {"vlan","macsec"}:require(type(link) is dict and bool(link.get("parent")),"SELECT EXACT PARENT")
    if kind=="macsec":
        require(bool(draft.get("enterprise")) or bool(link.get("cak") and link.get("ckn")),"ENTER CAK AND CKN OR CONFIGURE EAP")
    if kind=="wireguard":require(type(link) is dict and bool(link.get("privateKey")),"ENTER WIREGUARD PRIVATE KEY")
    doc=skeleton(kind,name,interface,technology)
    # New Mobile technology is selected once, not a mutation of native type.
    # All other fields pass through the real saved-profile typed compiler.
    clean=dict(draft)
    if kind=="mobile" and isinstance(mobile,dict):
        remaining={k:v for k,v in mobile.items() if k!="technology"}
        if remaining:clean["mobile"]=remaining
        else:clean.pop("mobile",None)
    return doc,clean

