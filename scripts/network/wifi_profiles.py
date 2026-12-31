"""Bounded native NetworkManager profile adapter. No secret retrieval or shell."""
import ipaddress
import json
import re
import sys
import unicodedata
from gi.repository import Gio, GLib
import gi
gi.require_version("NM", "1.0")
from gi.repository import NM

NM_NAME = "org.freedesktop.NetworkManager"
SETTINGS = NM_NAME + ".Settings"
CONNECTION = SETTINGS + ".Connection"
PROPS = "org.freedesktop.DBus.Properties"
ROOT = "/org/freedesktop/NetworkManager"
MAX_ROWS = 128
MAX_FRAME = 65536
UUID = re.compile(r"^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$")

class Refused(Exception):
    pass

def require(test, reason):
    if not test:
        raise Refused(reason)

def label(value):
    return "".join(c for c in str(value) if unicodedata.category(c) not in {"Cc","Cf"})[:128]

def mapping(variant):
    return {item.get_child_value(0).get_string():
            item.get_child_value(1).get_variant()
            for item in (variant.get_child_value(i) for i in range(variant.n_children()))}

def groups(variant):
    return {item.get_child_value(0).get_string(): mapping(item.get_child_value(1))
            for item in (variant.get_child_value(i) for i in range(variant.n_children()))}

def value(group, key, default=None):
    return group[key].unpack() if key in group else default

def encode(settings):
    return GLib.Variant("a{sa{sv}}", settings)

def ip_summary(group, family):
    method = value(group, "method", "")
    addresses = value(group, "address-data", [])
    dns = value(group, "dns-data", None)
    if dns is None:
        dns = []
        for item in value(group,"dns",[]):
            try:
                if family == 4:
                    item = int(item).to_bytes(4, byteorder=sys.byteorder)
                dns.append(str(ipaddress.ip_address(bytes(item))))
            except (ValueError, TypeError, OverflowError):
                dns = []
                break
    # Nontrivial address attributes must not be flattened by this editor.
    editable = method in ({"auto","manual","disabled"} if family==4 else {"auto","manual","disabled","link-local"})
    editable = editable and isinstance(addresses,list) and len(addresses)<=16
    editable = editable and all(set(row)=={"address","prefix"} for row in addresses)
    editable = editable and isinstance(dns,list) and len(dns)<=16
    editable = editable and ("address-data" in group or not value(group,"addresses",[]))
    try:
        editable = editable and all(ipaddress.ip_address(x).version==family for x in dns)
    except (ValueError, TypeError):
        editable = False
    return {"method":method, "addresses":[str(r.get("address",""))+"/"+str(r.get("prefix","")) for r in addresses[:16]],
            "gateway":str(value(group,"gateway","") or ""), "dns":[str(v) for v in dns[:16]],
            "ignoreAutoDns":bool(value(group,"ignore-auto-dns",False)), "editable":bool(editable)}

def summarize(settings, version, path, active, owner):
    c = settings.get("connection", {})
    kind=value(c,"type")
    require(kind in {"802-11-wireless","802-3-ethernet"}, "PROFILE TYPE NOT SUPPORTED")
    uid=value(c,"uuid")
    require(isinstance(uid,str) and UUID.fullmatch(uid),"INVALID PROFILE ID")
    wifi=settings.get("802-11-wireless",{})
    ssid=value(wifi,"ssid",[])
    ssid=label(bytes(ssid).decode("utf-8","replace"))
    key=value(settings.get("802-11-wireless-security",{}),"key-mgmt","none")
    return {"id":uid,"version":str(version),"path":path,"owner":owner,"name":label(value(c,"id","")),
            "type":"wifi" if kind=="802-11-wireless" else "ethernet","ssid":ssid,"security":label(key),
            "hidden":bool(value(wifi,"hidden",False)),"active":active,
            "autoconnect":bool(value(c,"autoconnect",True)),"priority":int(value(c,"autoconnect-priority",0)),
            "ipv4":ip_summary(settings.get("ipv4",{}),4),"ipv6":ip_summary(settings.get("ipv6",{}),6)}

def edit_ip(settings, name, draft, family):
    require(isinstance(draft,dict) and set(draft)=={"method","addresses","gateway","dns","ignoreAutoDns"}, "INVALID IP DRAFT")
    require(name in settings and ip_summary(settings[name],family)["editable"], "ADVANCED IP SETTINGS REQUIRE ADVANCED EDITOR")
    group=settings[name]
    method=draft["method"]
    require(method in ({"auto","manual","disabled"} if family==4 else {"auto","manual","disabled","link-local"}), "INVALID IP METHOD")
    require(type(draft["ignoreAutoDns"]) is bool and type(draft["addresses"]) is list and type(draft["dns"]) is list, "INVALID IP VALUES")
    require(len(draft["addresses"])<=16 and len(draft["dns"])<=16, "TOO MANY IP VALUES")
    require(all(type(x) is str and len(x)<=128 for x in draft["addresses"]+draft["dns"]) and type(draft["gateway"]) is str and len(draft["gateway"])<=128,"INVALID IP VALUE")
    try:
        ips=[ipaddress.ip_interface(x) for x in draft["addresses"]]
        dns=[ipaddress.ip_address(x) for x in draft["dns"]]
        gateway=ipaddress.ip_address(draft["gateway"]) if draft["gateway"] else None
    except (TypeError, ValueError):
        raise Refused("INVALID ADDRESS, PREFIX, GATEWAY OR DNS")
    require(all(x.version==family for x in ips+dns) and (gateway is None or gateway.version==family),"WRONG IP FAMILY")
    require(method!="manual" or bool(ips),"STATIC METHOD NEEDS AN ADDRESS")
    require(method not in {"disabled","link-local"} or (not ips and not dns and gateway is None and not draft["ignoreAutoDns"]), "CLEAR IP VALUES WHEN DISABLED/LINK-LOCAL")
    group["method"]=GLib.Variant("s",method)
    group["address-data"]=GLib.Variant("aa{sv}",[{"address":GLib.Variant("s",str(x.ip)),"prefix":GLib.Variant("u",x.network.prefixlen)} for x in ips])
    # NetworkManager's modern typed string DNS/address representation; do
    # not leave stale legacy parallel properties to override an explicit edit.
    group.pop("addresses",None)
    group.pop("dns",None)
    group["dns-data"]=GLib.Variant("as",[str(x) for x in dns])
    if gateway: group["gateway"]=GLib.Variant("s",str(gateway))
    else: group.pop("gateway",None)
    group["ignore-auto-dns"]=GLib.Variant("b",draft["ignoreAutoDns"])

def compile_edit(settings,draft):
    require(isinstance(draft,dict) and set(draft)<={"autoconnect","priority","ipv4","ipv6"} and bool(draft),"INVALID PROFILE DRAFT")
    c=settings["connection"]
    if "autoconnect" in draft:
        require(type(draft["autoconnect"]) is bool,"INVALID AUTOCONNECT")
        c["autoconnect"]=GLib.Variant("b",draft["autoconnect"])
    if "priority" in draft:
        require(type(draft["priority"]) is int and -999<=draft["priority"]<=999,"PRIORITY MUST BE -999 THROUGH 999")
        c["autoconnect-priority"]=GLib.Variant("i",draft["priority"])
    for family in (4,6):
        key="ipv"+str(family)
        if key in draft: edit_ip(settings,key,draft[key],family)
    variant=encode(settings)
    try:
        require(NM.SimpleConnection.new_from_dbus(variant).verify(),"NETWORKMANAGER VALIDATION REFUSED")
    except GLib.Error:
        raise Refused("NETWORKMANAGER VALIDATION REFUSED")
    return variant

class Native:
    def __init__(self):
        self.bus=Gio.bus_get_sync(Gio.BusType.SYSTEM,None)
        self.owner=self.bus.call_sync("org.freedesktop.DBus","/org/freedesktop/DBus","org.freedesktop.DBus","GetNameOwner",
            GLib.Variant("(s)",(NM_NAME,)),GLib.VariantType.new("(s)"),Gio.DBusCallFlags.NO_AUTO_START,2000,None).unpack()[0]
    def call(self,path,iface,method,args=None,result=None,timeout=2500):
        return self.bus.call_sync(self.owner,path,iface,method,args,GLib.VariantType.new(result) if result else None,
                                  Gio.DBusCallFlags.NO_AUTO_START,timeout,None)
    def prop(self,path,iface,key):
        return self.call(path,PROPS,"Get",GLib.Variant("(ss)",(iface,key)),"(v)").get_child_value(0).get_variant().unpack()
    def paths(self):
        rows=self.call(ROOT+"/Settings",SETTINGS,"ListConnections",None,"(ao)").unpack()[0]
        require(len(rows)<=MAX_ROWS,"PROFILE LIMIT EXCEEDED // USE ADVANCED EDITOR")
        return rows
    def active_paths(self):
        return {self.prop(path,NM_NAME+".Connection.Active","Connection") for path in self.prop(ROOT,NM_NAME,"ActiveConnections")}
    def read(self,path,active):
        first=self.prop(path,CONNECTION,"VersionId")
        data=self.call(path,CONNECTION,"GetSettings",None,"(a{sa{sv}})").get_child_value(0)
        last=self.prop(path,CONNECTION,"VersionId")
        require(first==last and first>0,"PROFILE CHANGED // REFRESH")
        return groups(data),first
    def update(self,path,version,settings):
        args=GLib.Variant.new_tuple(settings,GLib.Variant("u",65),
                                    GLib.Variant("a{sv}",{"version-id":GLib.Variant("t",version)}))
        self.call(path,CONNECTION,"Update2",args,"(a{sv})",20000)
    def delete(self,path):
        self.call(path,CONNECTION,"Delete",None,"()",20000)

def execute(request, backend):
    require(isinstance(request,dict) and request.get("action") in {"list","edit","delete"},"INVALID REQUEST")
    action=request["action"]
    paths=backend.paths()
    active=backend.active_paths()
    if action=="list":
        require(set(request)=={"action","type"} and request["type"] in {"wifi","ethernet"},"INVALID INVENTORY REQUEST")
        profiles=[]
        for path in paths:
            try:
                settings,version=backend.read(path,active)
                if value(settings.get("connection",{}),"type") not in {"802-11-wireless","802-3-ethernet"}: continue
                row=summarize(settings,version,path,path in active,backend.owner)
                if row["type"]==request["type"]: profiles.append(row)
            except GLib.Error:
                raise Refused("PROFILE INVENTORY CHANGED OR UNAVAILABLE // REFRESH")
        profiles.sort(key=lambda row:(not row["active"],row["name"].casefold(),row["id"]))
        return {"ok":True,"profiles":profiles}
    keys={"action","path","id","version","owner"}
    require(set(request)==keys|({"draft"} if action=="edit" else {"confirmed"}),"INVALID PROFILE REQUEST")
    path=request["path"]
    require(request["owner"]==backend.owner and path in paths,"PROFILE OWNER CHANGED // REFRESH")
    settings,version=backend.read(path,active)
    row=summarize(settings,version,path,path in active,backend.owner)
    require(row["id"]==request["id"] and str(version)==request["version"],"PROFILE CHANGED // REFRESH")
    if action=="delete":
        require(request["confirmed"] is True,"CONFIRM EXACT PROFILE DELETE")
        require(path not in backend.active_paths(),"DISCONNECT ACTIVE PROFILE BEFORE DELETE")
        backend.delete(path)
        require(path not in backend.paths(),"DELETE RECEIPT UNCONFIRMED // REFRESH")
        return {"ok":True,"notice":"PROFILE DELETED","id":row["id"]}
    variant=compile_edit(settings,request["draft"])
    backend.update(path,version,variant)
    current,new_version=backend.read(path,backend.active_paths())
    saved=summarize(current,new_version,path,path in backend.active_paths(),backend.owner)
    require(saved["id"]==row["id"],"PROFILE READBACK UNKNOWN // REFRESH")
    for key,expected in request["draft"].items():
        if key in {"autoconnect","priority"}: require(saved[key]==expected,"PROFILE READBACK DIFFERS // REFRESH")
        else:
            require(saved[key]["method"]==expected["method"] and saved[key]["ignoreAutoDns"]==expected["ignoreAutoDns"],"IP READBACK DIFFERS // REFRESH")
            require([str(ipaddress.ip_interface(x)) for x in saved[key]["addresses"]]==[str(ipaddress.ip_interface(x)) for x in expected["addresses"]],"ADDRESS READBACK DIFFERS // REFRESH")
            require([str(ipaddress.ip_address(x)) for x in saved[key]["dns"]]==[str(ipaddress.ip_address(x)) for x in expected["dns"]],"DNS READBACK DIFFERS // REFRESH")
            require((str(ipaddress.ip_address(saved[key]["gateway"])) if saved[key]["gateway"] else "")==(str(ipaddress.ip_address(expected["gateway"])) if expected["gateway"] else ""),"GATEWAY READBACK DIFFERS // REFRESH")
    return {"ok":True,"notice":"SAVED PROFILE // NEXT CONNECTION USES SETTINGS","profile":saved}

def main():
    try:
        line=sys.stdin.buffer.readline(MAX_FRAME+1)
        require(len(line)<=MAX_FRAME and line.endswith(b"\n"),"INVALID REQUEST FRAME")
        request=json.loads(line)
        result=execute(request,Native())
    except Refused as e: result={"ok":False,"notice":str(e)}
    except (GLib.Error, ValueError, TypeError, KeyError, AttributeError):
        result={"ok":False,"notice":"NETWORKMANAGER REQUEST REFUSED OR OUTCOME UNKNOWN // REFRESH"}
    print(json.dumps(result,ensure_ascii=True,separators=(",",":")))

if __name__=="__main__": main()
