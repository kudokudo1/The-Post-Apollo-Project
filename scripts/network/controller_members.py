"""Exact native bridge/bond port ownership. No activation or profile deletion."""
import re, uuid
from gi.repository import GLib, NM

class MemberRefused(Exception):pass

def require(condition,msg):
    if not condition:raise MemberRefused(msg)

def val(g,k,d=None):return g[k].unpack() if k in g else d

def alias(g,a,b):
    x=val(g,a,"") or "";y=val(g,b,"") or ""
    return x or y, bool(x and y and x!=y)

def relationship(settings):
    c=settings.get("connection",{});controller,conflict=alias(c,"controller","master");port,conflict2=alias(c,"port-type","slave-type")
    return controller,port,conflict or conflict2

def parent_identity(settings):
    c=settings["connection"];return val(c,"uuid"),val(c,"type"),val(c,"interface-name","") or ""

def receipt(path,s,version,active,owner):
    c=s["connection"]
    return {"id":val(c,"uuid"),"path":path,"version":str(version),"owner":owner,"name":val(c,"id","") or "","active":path in active,"type":val(c,"type","") or "","interfaceName":val(c,"interface-name","") or "","mtu":val(s.get("802-3-ethernet",{}),"mtu",0)}

def members(parent,snapshots,active,owner):
    uid,kind,name=parent_identity(parent);rows=[]
    for path,s,version in snapshots:
        target,port,conflict=relationship(s)
        if target not in (uid,name) or not target or port!=kind:continue
        row=receipt(path,s,version,active,owner)
        # Interface references are visible, but never mutated by an ambiguous
        # identity. Controller rename likewise cannot strand these references.
        row["association"]="uuid" if target==uid else "interface"
        row["editable"]=not conflict and target==uid and row["type"]=="802-3-ethernet" and not row["active"] and len([1 for _,d,_ in snapshots if val(d.get("connection",{}),"uuid")==row["id"]])==1
        rows.append(row)
    return sorted(rows,key=lambda r:(r["name"].casefold(),r["id"]))

def controller_rename_guard(parent,new_name,snapshots):
    uid,kind,name=parent_identity(parent)
    if new_name==name:return
    require(not any(name and name in {val(s.get("connection",{}),"controller"),val(s.get("connection",{}),"master")} for _,s,_ in snapshots),"MEMBER REFERENCES CONTROLLER INTERFACE // RENAME IN ADVANCED EDITOR")
    require(not any(new_name==val(s.get("connection",{}),"interface-name") and val(s.get("connection",{}),"uuid")!=uid for _,s,_ in snapshots),"INTERFACE NAME ALREADY BOUND // CHOOSE ANOTHER")

def valid_member_name(name):return type(name) is str and 0<len(name)<=128 and name.strip()==name and not any(ord(c)<32 or ord(c)==127 for c in name)
def valid_mtu(n):return type(n) is int and 0<=n<=65535

def add_port(parent,device,name,mtu,snapshots):
    uid,kind,_=parent_identity(parent)
    require(kind in {"bridge","bond","team"} and valid_member_name(name) and valid_mtu(mtu),"INVALID CONTROLLER MEMBER DRAFT")
    mac=device.get("permanentMac","");iface=device.get("name","")
    require(device.get("ready") is True and device.get("active") is False and type(iface) is str and re.fullmatch(r"[A-Za-z0-9_.:@-]{1,15}",iface) and type(mac) is str and re.fullmatch(r"(?:[0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}",mac),"SELECT EXACT INACTIVE MANAGED ETHERNET DEVICE")
    # Existing relationship on this hardware/interface must be handled by the
    # original owner, never replaced/converted by an Add action.
    for _,s,_ in snapshots:
        r,p,_=relationship(s)
        if not r:continue
        g=s.get("802-3-ethernet",{});raw=val(g,"mac-address",[])
        require(val(s.get("connection",{}),"interface-name")!=iface and (not isinstance(raw,(bytes,list,tuple)) or bytes(raw or [])!=bytes.fromhex(mac.replace(":",""))),"DEVICE ALREADY HAS A CONTROLLER PORT PROFILE")
    v=GLib.Variant;new=str(uuid.uuid4())
    return {"connection":{"id":v("s",name),"uuid":v("s",new),"type":v("s","802-3-ethernet"),"interface-name":v("s",iface),"controller":v("s",uid),"master":v("s",uid),"port-type":v("s",kind),"slave-type":v("s",kind),"autoconnect":v("b",False)},"802-3-ethernet":{"mac-address":v("ay",bytes.fromhex(mac.replace(":",""))),"mtu":v("u",mtu)},**({kind+"-port":{}} if kind in {"bridge","team"} else {})}

def edit_port(s,draft):
    require(type(draft) is dict and set(draft)=={"name","mtu"} and valid_member_name(draft["name"]) and valid_mtu(draft["mtu"]),"INVALID PORT NAME OR MTU")
    s["connection"]["id"]=GLib.Variant("s",draft["name"]);s["802-3-ethernet"]["mtu"]=GLib.Variant("u",draft["mtu"])

def detach_port(s):
    # Preserve the saved original profile and UUID; explicitly disable auto
    # connection so detaching never changes live networking as a side effect.
    c=s["connection"]
    for k in ("controller","master","port-type","slave-type"):c.pop(k,None)
    c["autoconnect"]=GLib.Variant("b",False)
    s.pop("bridge-port",None);s.pop("bond-port",None);s.pop("team-port",None)
    s.setdefault("ipv4",{"method":GLib.Variant("s","disabled")});s.setdefault("ipv6",{"method":GLib.Variant("s","disabled")})
