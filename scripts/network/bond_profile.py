"""Typed native Bond controller options. Port relationships have a separate owner."""
import ipaddress
import re
import gi
gi.require_version("NM","1.0")
from gi.repository import GLib, NM

class BondRefused(Exception):
    pass

def require(condition, message):
    if not condition: raise BondRefused(message)

MODES=("balance-rr","active-backup","balance-xor","broadcast","802.3ad","balance-tlb","balance-alb")
ARP_MODES=set(MODES[:4])
PRIMARY_MODES={"active-backup","balance-tlb","balance-alb"}
FIELDS={"interfaceName","mode","monitoring","frequency","upDelay","downDelay","arpTargets","primary","mtu"}
KNOWN={"mode","miimon","updelay","downdelay","arp_interval","arp_ip_target","primary"}
MAX_MS=2147483647
def value(group,key,default=None):
    return group[key].unpack() if key in group else default
def ifname(value_):
    return type(value_) is str and value_ not in {".",".."} and bool(re.fullmatch(r"[A-Za-z0-9_.-]{1,15}",value_))
def bounded_number(v,fallback):
    try:return int(v) if type(v) is str and re.fullmatch(r"\d+",v) and int(v)<=MAX_MS else fallback
    except (ValueError,OverflowError):return fallback
def mode_name(v):
    return MODES[int(v)] if type(v) is str and v in tuple(map(str,range(7))) else v
def canonical_targets(value_):
    require(type(value_) is list and 1<=len(value_)<=16,"ADD 1 THROUGH 16 ARP TARGET ADDRESSES")
    out=[]
    for target in value_:
        require(type(target) is str and len(target)<=15,"INVALID IPV4 ARP TARGET")
        try:addr=ipaddress.IPv4Address(target)
        except ValueError:raise BondRefused("INVALID IPV4 ARP TARGET")
        require(not addr.is_unspecified and not addr.is_multicast and str(addr)!="255.255.255.255","INVALID ARP TARGET")
        out.append(str(addr))
    require(len(set(out))==len(out),"DUPLICATE ARP TARGET")
    return out

def summary(settings):
    g=settings.get("bond",{});c=settings.get("connection",{});w=settings.get("802-3-ethernet",{})
    raw=value(g,"options",{})
    if not isinstance(raw,dict):raw={}
    mode=mode_name(raw.get("mode","balance-rr"))
    arp=bounded_number(raw.get("arp_interval","0"),0)
    mii=bounded_number(raw.get("miimon","100" if not arp else "0"),0)
    monitor="arp" if arp>0 else "mii"
    targets=[x for x in re.split(r"[, ]+",raw.get("arp_ip_target","")) if x]
    up=bounded_number(raw.get("updelay","0"),0);down=bounded_number(raw.get("downdelay","0"),0)
    primary=raw.get("primary","")
    # The other options are not edited by this form; preserve exact keys and
    # values. The native library remains the final combination validator.
    editable="bond" in settings and mode in MODES and ifname(value(c,"interface-name",""))
    return {"type":"bond","interfaceName":value(c,"interface-name","") or "",
            "mode":mode,"monitoring":monitor,"frequency":arp if monitor=="arp" else mii,
            "upDelay":up,"downDelay":down,"arpTargets":targets,"primary":primary,
            "mtu":value(w,"mtu",0),"editableFields":sorted(FIELDS) if editable else [],
            "advancedOptions":sorted(set(raw)-KNOWN)}

def integer(v,lo,hi,message):
    require(type(v) is int and lo<=v<=hi,message)
    return v

def edit(settings,draft):
    info=summary(settings)
    require(type(draft) is dict and bool(draft) and set(draft)<=set(info["editableFields"]),"INAPPLICABLE OR ADVANCED BOND SETTINGS")
    g=settings["bond"];c=settings["connection"]
    options=dict(value(g,"options",{}))
    if "interfaceName" in draft:
        require(ifname(draft["interfaceName"]),"INVALID BOND INTERFACE NAME")
        c["interface-name"]=GLib.Variant("s",draft["interfaceName"])
        # Preserve legacy alias only when present; both describe one interface.
        if "interface-name" in g:g["interface-name"]=GLib.Variant("s",draft["interfaceName"])
    if "mtu" in draft:
        mtu=integer(draft["mtu"],0,65535,"MTU MUST BE 0 THROUGH 65535 BYTES")
        settings.setdefault("802-3-ethernet",{})["mtu"]=GLib.Variant("u",mtu)
    option_fields=set(draft)-{"interfaceName","mtu"}
    if not option_fields:return
    mode=draft.get("mode",info["mode"])
    require(type(mode) is str and mode in MODES,"INVALID BOND MODE")
    if "mode" in draft:options["mode"]=mode
    monitor=draft.get("monitoring",info["monitoring"])
    require(monitor in {"mii","arp"},"INVALID LINK MONITORING")
    prior_monitor=info["monitoring"]
    changed_monitor=monitor!=prior_monitor
    if monitor=="arp":
        require(mode in ARP_MODES,"ARP MONITORING IS NOT AVAILABLE FOR THIS MODE // CHOOSE MII")
    monitor_related=bool(option_fields&{"monitoring","frequency","upDelay","downDelay","arpTargets"})
    if monitor_related:
        if monitor=="mii":
            require("arpTargets" not in draft or draft["arpTargets"]==[],"ARP TARGETS REQUIRE ARP MONITORING")
            frequency=integer(draft.get("frequency",100 if changed_monitor else info["frequency"]),0,MAX_MS,"INVALID MII FREQUENCY")
            up=integer(draft.get("upDelay",0 if changed_monitor else info["upDelay"]),0,MAX_MS,"INVALID LINK UP DELAY")
            down=integer(draft.get("downDelay",0 if changed_monitor else info["downDelay"]),0,MAX_MS,"INVALID LINK DOWN DELAY")
            require((frequency and up%frequency==0 and down%frequency==0) or (not up and not down),"LINK DELAYS MUST BE MULTIPLES OF MII FREQUENCY")
            options["miimon"]=str(frequency);options["updelay"]=str(up);options["downdelay"]=str(down)
            if changed_monitor:
                options["arp_interval"]="0";options.pop("arp_ip_target",None)
        else:
            require(not draft.get("upDelay",0) and not draft.get("downDelay",0),"LINK UP/DOWN DELAYS REQUIRE MII")
            frequency=integer(draft.get("frequency",1000 if changed_monitor else info["frequency"]),1,MAX_MS,"INVALID ARP FREQUENCY")
            targets=canonical_targets(draft.get("arpTargets",info["arpTargets"]))
            options["arp_interval"]=str(frequency);options["arp_ip_target"]=",".join(targets)
            if changed_monitor:
                options["miimon"]="0";options.pop("updelay",None);options.pop("downdelay",None)
    if "primary" in draft:
        primary=draft["primary"]
        require(type(primary) is str and (not primary or mode in PRIMARY_MODES and ifname(primary)),"PRIMARY REQUIRES ACTIVE BACKUP OR ADAPTIVE MODE")
        if primary:options["primary"]=primary
        else:options.pop("primary",None)
    # Never silently strip other mode-specific options: refuse unsupported
    # combinations via libnm instead of mutating unrelated advanced values.
    for name in KNOWN&set(options):
        require(NM.SettingBond.validate_option(name,options[name]),"NETWORKMANAGER REFUSED BOND OPTION "+name)
    g["options"]=GLib.Variant("a{ss}",options)

