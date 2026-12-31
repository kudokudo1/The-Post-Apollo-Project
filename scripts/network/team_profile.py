"""Deprecated native Team profile authoring, no teamd launch or activation.
Patch the actual teamd JSON directly: libnm's individual property setters
rebuild config and otherwise discard unknown existing fields.
"""
import copy,ipaddress,json,re
from gi.repository import GLib,NM

class TeamRefused(Exception):pass

def require(ok,msg):
    if not ok:raise TeamRefused(msg)

def val(g,k,d=None):return g[k].unpack() if k in g else d
MAX_BYTES=8192
RUNNERS={"broadcast","roundrobin","activebackup","loadbalance","lacp","random"}
MAC_POLICIES={"same_all","by_active","only_active"}
AGG={"lacp_prio","lacp_prio_stable","bandwidth","count","port_options"}
HASHES={"eth","vlan","ipv4","ipv6","ip","l3","tcp","udp","sctp","l4"}
WATCHERS={"ethtool","arp_ping","nsna_ping"}
# key: (JSON path, type, default, bounds or enum). -1/empty means omitted,
# not a fabricated active timer; values are then supplied by teamd defaults.
FIELDS={
 "notifyPeersCount":(("notify_peers","count"),"int",-1,0,2147483647),"notifyPeersInterval":(("notify_peers","interval"),"int",-1,0,2147483647),
 "mcastRejoinCount":(("mcast_rejoin","count"),"int",-1,0,2147483647),"mcastRejoinInterval":(("mcast_rejoin","interval"),"int",-1,0,2147483647),
 "hwaddr":(("hwaddr",),"mac",""),"runner":(("runner","name"),"enum","",RUNNERS),
 "hwaddrPolicy":(("runner","hwaddr_policy"),"enum","",MAC_POLICIES),"active":(("runner","active"),"bool",True),"fastRate":(("runner","fast_rate"),"bool",False),
 "sysPrio":(("runner","sys_prio"),"int",-1,0,65535),"minPorts":(("runner","min_ports"),"int",-1,1,255),"aggPolicy":(("runner","agg_select_policy"),"enum","",AGG),
 "txHash":(("runner","tx_hash"),"hash",[]),"txBalancer":(("runner","tx_balancer","name"),"enum","",{"basic"}),
 "txBalancerInterval":(("runner","tx_balancer","balancing_interval"),"int",-1,0,2147483647),
}
WATCH_FIELDS={"delay_up":("int",0,2147483647),"delay_down":("int",0,2147483647),"interval":("int",1,2147483647),"init_wait":("int",0,2147483647),"missed_max":("int",1,2147483647),"target_host":("ip",),"source_host":("ip",),"validate_active":("bool",),"validate_inactive":("bool",),"send_always":("bool",)}
WATCH_FOR={"ethtool":{"delay_up","delay_down"},"arp_ping":{"interval","init_wait","missed_max","target_host","source_host","validate_active","validate_inactive","send_always"},"nsna_ping":{"interval","init_wait","missed_max","target_host"}}

def parse(raw):
    require(type(raw) is str and len(raw.encode("utf-8"))<=MAX_BYTES,"TEAM JSON LIMIT // 8192 UTF-8 BYTES")
    def pairs(items):
        d={}
        for k,v in items:
            require(k not in d,"DUPLICATE TEAM JSON KEY");d[k]=v
        return d
    def depth(v,n=0):
        require(n<=12,"TEAM JSON NESTING LIMIT")
        if isinstance(v,dict):
            require(len(v)<=128,"TEAM JSON OBJECT LIMIT")
            for k,x in v.items():require(len(k)<=128,"TEAM JSON KEY LIMIT");depth(x,n+1)
        elif isinstance(v,list):
            require(len(v)<=128,"TEAM JSON ARRAY LIMIT")
            for x in v:depth(x,n+1)
    try:d=json.loads(raw or "{}",object_pairs_hook=pairs,parse_constant=lambda _: (_ for _ in ()).throw(ValueError()))
    except (ValueError,RecursionError,UnicodeError):raise TeamRefused("INVALID TEAM JSON // EXPECT ONE OBJECT")
    require(type(d) is dict,"TEAM JSON MUST BE AN OBJECT");depth(d);return d

def get(d,path,fallback):
    for k in path:
        if type(d) is not dict or k not in d:return fallback
        d=d[k]
    return d

def set_path(d,path,value,remove=False):
    for k in path[:-1]:
        if k not in d:
            if remove:return
            d[k]={}
        require(type(d[k]) is dict,"ADVANCED TEAM JSON STRUCTURE CONFLICT // USE RAW JSON")
        d=d[k]
    if remove:d.pop(path[-1],None)
    else:d[path[-1]]=value

def valid(value,spec,allow_default=True):
    mode,default,*args=spec
    if allow_default and type(value) is type(default) and value==default:return True
    if mode=="int":return type(value) is int and args[0]<=value<=args[1]
    if mode=="bool":return type(value) is bool
    if mode=="enum":return type(value) is str and value in args[0]
    if mode=="hash":return type(value) is list and len(value)<=len(HASHES) and all(type(x) is str and x in HASHES for x in value) and len(set(value))==len(value)
    if mode=="mac":return type(value) is str and bool(re.fullmatch(r"(?:[0-9a-fA-F]{2}:){5}[0-9a-fA-F]{2}",value)) and not int(value[:2],16)&1
    return False

def validate_watcher(w):
    require(type(w) is dict and w.get("name") in WATCHERS,"INVALID TEAM LINK WATCHER")
    name=w["name"]
    for k,spec in WATCH_FIELDS.items():
        if k not in w:continue
        require(k in WATCH_FOR[name],"LINK WATCHER FIELD NOT APPLICABLE")
        x=w[k]
        if spec[0]=="int":require(type(x) is int and spec[1]<=x<=spec[2],"INVALID LINK WATCHER NUMBER")
        elif spec[0]=="bool":require(type(x) is bool,"INVALID LINK WATCHER SWITCH")
        else:
            try:require(type(x) is str and ipaddress.ip_address(x).version==(4 if name=="arp_ping" else 6),"LINK WATCHER NEEDS EXACT IP FAMILY")
            except ValueError:raise TeamRefused("INVALID LINK WATCHER HOST")
    if name!="ethtool":require("target_host" in w,"LINK WATCHER TARGET HOST REQUIRED")

def validate_config(d):
    for key,(path,*spec) in FIELDS.items():
        x=get(d,path,None)
        if x is not None:require(valid(x,spec,False),"INVALID TEAM FIELD // "+key)
    w=d.get("link_watch")
    if w is not None:
        if isinstance(w,list):require(len(w)<=16,"TEAM LINK WATCHER LIMIT");[validate_watcher(x) for x in w]
        else:validate_watcher(w)
    # Verify recognized config fields native parser agrees with our projection.
    s=NM.SettingTeam.new();s.props.config=json.dumps(d,ensure_ascii=False,separators=(",",":"))
    for key,native in {"runner":"runner","hwaddrPolicy":"runner_hwaddr_policy","txHash":"runner_tx_hash","active":"runner_active","fastRate":"runner_fast_rate","sysPrio":"runner_sys_prio","minPorts":"runner_min_ports","aggPolicy":"runner_agg_select_policy","notifyPeersCount":"notify_peers_count","notifyPeersInterval":"notify_peers_interval","mcastRejoinCount":"mcast_rejoin_count","mcastRejoinInterval":"mcast_rejoin_interval","txBalancer":"runner_tx_balancer","txBalancerInterval":"runner_tx_balancer_interval"}.items():
        x=get(d,FIELDS[key][0],None)
        if x is not None:require(getattr(s.props,native)==x,"LIBNM TEAM CONFIG PROJECTION DIFFERS // "+key)
    return s

def config_source(settings):
    g=settings.get("team",{});raw=val(g,"config",None)
    if raw is not None:return raw
    # Newer D-Bus profiles may have structured properties without config.
    variant=GLib.Variant("a{sa{sv}}",settings)
    return NM.SimpleConnection.new_from_dbus(variant).get_setting_team().props.config or "{}"

def summary(settings):
    g=settings.get("team",{});c=settings.get("connection",{});wired=settings.get("802-3-ethernet",{})
    info={"type":"team","interfaceName":val(c,"interface-name","") or "","mtu":val(wired,"mtu",0),"legacy":True,"rawAvailable":False,"structuredEditable":False,"watcherEditable":False,"watcher":{},"editableFields":["interfaceName","mtu"] if "team" in settings else []}
    try:
        raw=config_source(settings);info["rawAvailable"]=type(raw) is str and len(raw.encode("utf-8"))<=MAX_BYTES
        d=parse(raw)
        validate_config(d);info["structuredEditable"]=True
        for key,(path,mode,default,*_) in FIELDS.items():info[key]=get(d,path,default)
        w=d.get("link_watch",{})
        info["watcherEditable"]=isinstance(w,dict) and (not w or w.get("name") in WATCHERS)
        if info["watcherEditable"]:info["watcher"]={k:x for k,x in w.items() if k=="name" or k in WATCH_FIELDS}
        else:info["watcherCount"]=len(w) if isinstance(w,list) else 0
        info["editableFields"]+=list(FIELDS)+(["watcher"] if info["watcherEditable"] else [])+["rawConfig"]
    except (TeamRefused,GLib.Error,TypeError,AttributeError,UnicodeError):
        if info["rawAvailable"]:info["editableFields"].append("rawConfig")
    return info

def edit(settings,draft):
    info=summary(settings)
    require(type(draft) is dict and bool(draft) and set(draft)<=set(info["editableFields"]),"INAPPLICABLE TEAM PROFILE SETTINGS")
    c=settings["connection"];g=settings["team"]
    if "interfaceName" in draft:
        name=draft["interfaceName"];require(type(name) is str and NM.utils_is_valid_iface_name(name),"INVALID TEAM INTERFACE NAME")
        c["interface-name"]=GLib.Variant("s",name)
        if "interface-name" in g:g["interface-name"]=GLib.Variant("s",name)
    if "mtu" in draft:
        n=draft["mtu"];require(type(n) is int and 0<=n<=65535,"INVALID TEAM MTU")
        settings.setdefault("802-3-ethernet",{})["mtu"]=GLib.Variant("u",n)
    changes=set(draft)&(set(FIELDS)|{"watcher","rawConfig"})
    if not changes:return
    if "rawConfig" in changes:
        require(changes=={"rawConfig"},"SAVE RAW OR STRUCTURED TEAM CONFIG SEPARATELY")
        raw=draft["rawConfig"];d=parse(raw)
    else:
        d=parse(config_source(settings));raw=None
        for key in changes&set(FIELDS):
            path,*spec=FIELDS[key];x=draft[key];require(valid(x,spec),"INVALID TEAM FIELD // "+key)
            # Empty string / -1 = use actual native defaults.
            set_path(d,path,x,remove=x in ("",-1) and type(x) is not bool)
        if "watcher" in changes:
            w=draft["watcher"];require(type(w) is dict and set(w)<={"name",*WATCH_FIELDS},"INVALID TEAM LINK WATCHER DRAFT")
            old=d.get("link_watch",{})
            if not w or w.get("name")=="":d.pop("link_watch",None)
            else:
                require(isinstance(old,dict),"MULTIPLE WATCHERS REQUIRE RAW JSON")
                merged=copy.deepcopy(old) if old.get("name")==w.get("name") else {}
                merged.update(w)
                if merged.get("source_host")=="":merged.pop("source_host",None)
                validate_watcher(merged);d["link_watch"]=merged
        raw=json.dumps(d,ensure_ascii=False,separators=(",",":"))
    parse(raw);s=validate_config(d);s.props.config=raw
    # Use libnm serialization to emit consistent config + native projections.
    conn=NM.SimpleConnection.new();conn.add_setting(s)
    native=conn.to_dbus(NM.ConnectionSerializationFlags.ALL).get_child_value(0).get_child_value(1)
    encoded={native.get_child_value(i).get_child_value(0).unpack():native.get_child_value(i).get_child_value(1).get_variant() for i in range(native.n_children())}
    known={p.name for p in s.list_properties()}-{"name","config"}
    for key in known:g.pop(key,None)
    g.update(encoded);g["config"]=GLib.Variant("s",raw)
