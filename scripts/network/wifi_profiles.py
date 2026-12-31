"""Bounded native NetworkManager profile adapter. No secret retrieval or shell."""
import ipaddress
import hashlib
import profile_quarantine as quarantine
import ethernet_profile as wired_link
import infiniband_profile as ib_link
import bond_profile as bond_link
import dsl_profile as dsl_link
import vpn_inventory as vpn_read
import virtual_link_profile as virtual_link
import macsec_profile as macsec_link
import mobile_profile as mobile_link
import wireguard_profile as wg_link
import json
import re
import sys
import unicodedata
import uuid
import time
import os
import pwd
from urllib.parse import urlsplit
from gi.repository import Gio, GLib
import profile_creation as create_link
import hotspot_profile as hotspot_link
import gi
gi.require_version("NM", "1.0")
from gi.repository import NM
import bridge_profile as bridge_link
import team_profile as team_link
import controller_members as controller_link

NM_NAME = "org.freedesktop.NetworkManager"
SETTINGS = NM_NAME + ".Settings"
CONNECTION = SETTINGS + ".Connection"
PROPS = "org.freedesktop.DBus.Properties"
ROOT = "/org/freedesktop/NetworkManager"
MAX_ROWS = 128
MAX_FRAME = 65536
MAX_PAC_SCRIPT = 1024*1024 # installed libnm native byte limit
MAX_PAC_FRAME = 6*MAX_PAC_SCRIPT+MAX_FRAME # worst-case JSON escaping only for explicit PAC edit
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

def ip_methods(family):
    return {"auto","manual","disabled","link-local","shared"} | ({"dhcp","ignore"} if family==6 else set())

def ip_route_summary(group, family):
    raw=value(group,"route-data",[])
    editable=isinstance(raw,list) and len(raw)<=16 and ("route-data" in group or not value(group,"routes",[]))
    rows=[]
    for r in raw[:16]:
        if not isinstance(r,dict) or not {"dest","prefix"}<=set(r):
            editable=False;continue
        if not set(r)<={"dest","prefix","next-hop","metric"}: editable=False
        try:
            dest=ipaddress.ip_network(f"{r['dest']}/{r['prefix']}",strict=False)
            hop=ipaddress.ip_address(r["next-hop"]) if r.get("next-hop") else None
            if dest.version!=family or (hop and hop.version!=family): editable=False
            rows.append({"dest":str(dest.network_address),"prefix":str(dest.prefixlen),"nextHop":str(hop) if hop else "","metric":str(r.get("metric",-1))})
        except (TypeError,ValueError): editable=False
    return rows,bool(editable)

def ip_extra_summary(group,family):
    routes,route_editable=ip_route_summary(group,family)
    return {"dnsSearch":value(group,"dns-search",[]),"dhcpId":value(group,"dhcp-client-id" if family==4 else "dhcp-duid","") or "",
            "routes":routes,"routesEditable":route_editable,
            **({"privacy":value(group,"ip6-privacy",-1),"addrGenMode":value(group,"addr-gen-mode",3)} if family==6 else {})}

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
    editable = method in ip_methods(family)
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
            "ignoreAutoDns":bool(value(group,"ignore-auto-dns",False)), "editable":bool(editable), **ip_extra_summary(group,family)}

# Only personal Wi-Fi whose non-secret settings are understood. A credential
# update contains a secret, unlike ordinary Update2, and must not accidentally
# replace another setting's unrelated secrets or an agent-owned password.
PERSONAL_SETTINGS={"connection","802-11-wireless","802-11-wireless-security","ipv4","ipv6","proxy","match","link","ethtool","user","tc"}
def password_editable(settings):
    sec=settings.get("802-11-wireless-security",{})
    return value(settings.get("connection",{}),"type")=="802-11-wireless" and value(sec,"key-mgmt") in {"wpa-psk","sae"} and value(sec,"psk-flags",0)==0 and set(settings)<=PERSONAL_SETTINGS

# Gear returns an allowlisted, non-secret projection rather than the whole
# GetSettings dictionary. Each section is independently patchable.
PROFILE_TYPES={"802-11-wireless":"wifi","802-3-ethernet":"ethernet","bluetooth":"bluetooth","infiniband":"infiniband","pppoe":"dsl","bond":"bond","bridge":"bridge","ip-tunnel":"ip-tunnel","vlan":"vlan","macsec":"macsec","gsm":"mobile","cdma":"mobile","team":"team","wireguard":"wireguard"}
# Passive inventory remains available independently; only PROFILE_TYPES admits versioned profile editing.
EXTRA_PROFILE_TYPES={"infiniband":{"infiniband"},"mobile":{"gsm","cdma"},"dsl":{"pppoe","adsl"},
                     "bond":{"bond"},"bridge":{"bridge"},"ip-tunnel":{"ip-tunnel"},"macsec":{"macsec"},
                     "team":{"team"},"vlan":{"vlan"},"wireguard":{"wireguard"}}
EXTRA_DEVICE_TYPES={"infiniband":int(NM.DeviceType.INFINIBAND),"mobile":int(NM.DeviceType.MODEM),"dsl":int(NM.DeviceType.ADSL),
                    "bond":int(NM.DeviceType.BOND),"bridge":int(NM.DeviceType.BRIDGE),"ip-tunnel":int(NM.DeviceType.IP_TUNNEL),
                    "macsec":int(NM.DeviceType.MACSEC),"team":int(NM.DeviceType.TEAM),"vlan":int(NM.DeviceType.VLAN),
                    "wireguard":int(NM.DeviceType.WIREGUARD)}
def vpn_profile_inventory(request,backend,paths,active):
    require(set(request)=={"action","type"} and type(request["type"]) is str and request["type"] in vpn_read.MODES,"INVALID VPN INVENTORY REQUEST")
    mode=request["type"];rows=[];unclassified=0;receipts=trash_rows(backend);counts={}
    for path in paths:
        data,version=backend.read(path,active)
        c=data.get("connection",{})
        uid=value(c,"uuid")
        if isinstance(uid,str):counts[uid]=counts.get(uid,0)+1
        if value(c,"type")!="vpn":continue
        group=data.get("vpn",{})
        # Only service type and the plugin's exact protocol discriminator
        # are projected. Never expose VPN data dictionaries or secret fields.
        service=value(group,"service-type","")
        classified=vpn_read.mode_for(service,value(group,"data",{}))
        if service==vpn_read.PREFIX+"openconnect" and classified is None and vpn_read.MODES[mode][0]=="openconnect":unclassified+=1
        if classified!=mode:continue
        uid=value(c,"uuid")
        require(type(uid) is str and UUID.fullmatch(uid),"INVALID VPN PROFILE ID")
        if marker(data) or uid in receipts:continue
        rows.append({"id":uid,"path":path,"owner":backend.owner,"version":str(version),"name":label(value(c,"id","")),"nativeType":vpn_read.MODES[mode][0],"active":path in active})
    rows.sort(key=lambda row:(not row["active"],row["name"].casefold(),row["id"]))
    capability=getattr(backend,"vpn_capability",vpn_read.capabilities)(mode)
    for row in rows:row["editable"]=not row["active"] and capability["editorPresent"] and capability["protocolAvailable"] and counts[row["id"]]==1
    return {"ok":True,"type":mode,"devices":[],"savedProfiles":rows,"plugin":capability,"unclassifiedCount":unclassified,"notice":"NETWORKMANAGER VPN INVENTORY"}
def last_used_inventory(request,backend,paths,active):
    require(set(request)=={"action","type"} and request["type"] in {"last-used","favorites"},"INVALID MEMORY INVENTORY REQUEST")
    history=request["type"]=="last-used"
    receipts=trash_rows(backend);rows=[];counts={};trash_excluded=0;no_time=0
    for path in paths:
        data,version=backend.read(path,active);c=data.get("connection",{})
        uid=value(c,"uuid");native=value(c,"type")
        if not isinstance(uid,str) or not UUID.fullmatch(uid):continue
        counts[uid]=counts.get(uid,0)+1
        # Any quarantine marker/receipt (even conflict) is never an ordinary
        # recent. No restore, state repair or activation on inventory reads.
        if marker(data) or uid in receipts:
            trash_excluded+=1;continue
        stamp=value(c,"timestamp",0)
        if type(stamp) is not int or not 0<stamp<=8640000000000:
            no_time+=1
            if history:continue
            stamp=None
        profile_type=PROFILE_TYPES.get(native,"")
        mode=profile_type or next((kind for kind,types in EXTRA_PROFILE_TYPES.items() if native in types),"")
        if hotspot_link.is_ap(data,value):
            mode="hotspot";profile_type="" if history else "wifi"
        if native=="vpn":
            group=data.get("vpn",{})
            mode=vpn_read.mode_for(value(group,"service-type",""),value(group,"data",{})) or "vpn"
        rows.append({"id":uid,"path":path,"owner":backend.owner,"version":str(version),"name":label(value(c,"id","")),
                     "nativeType":native if native in PROFILE_TYPES or any(native in types for types in EXTRA_PROFILE_TYPES.values()) or native=="vpn" else "other",
                     "modeId":mode,"profileType":profile_type,"timestamp":stamp,"active":path in active})
    rows.sort(key=lambda row:(-(row["timestamp"] or 0),row["id"],row["path"]) if history else (row["name"].casefold(),row["id"],row["path"]))
    vpn_caps={}
    for row in rows:
        row["favoriteEligible"]=counts[row["id"]]==1
        if row["modeId"] in vpn_read.MODES:
            mode=row["modeId"]
            if mode not in vpn_caps:vpn_caps[mode]=getattr(backend,"vpn_capability",vpn_read.capabilities)(mode)
            caps=vpn_caps[mode]
            row["editable"]=bool(not row["active"] and counts[row["id"]]==1 and caps["editorPresent"] and caps["protocolAvailable"])
        else:row["editable"]=bool(row["profileType"] and counts[row["id"]]==1)
    return {"ok":True,"type":request["type"],"devices":[],"savedProfiles":rows,"trashExcludedCount":trash_excluded,
            "unavailableTimeCount":no_time,"notice":"LAST USED // ACTUAL NETWORKMANAGER TIMESTAMP" if history else "FAVORITES // CURRENT SAVED PROFILE IDENTITIES"}
def extra_inventory(request,backend,paths,active):
    if isinstance(request,dict) and request.get("type") in {"last-used","favorites"}:return last_used_inventory(request,backend,paths,active)
    if isinstance(request,dict) and isinstance(request.get("type"),str) and request["type"] in vpn_read.MODES:
        return vpn_profile_inventory(request,backend,paths,active)
    require(set(request)=={"action","type"} and type(request["type"]) is str and request["type"] in EXTRA_PROFILE_TYPES,"INVALID BEARER INVENTORY REQUEST")
    kind=request["type"]; rows=[]; matched=set()
    receipts=trash_rows(backend) if kind in PROFILE_TYPES.values() else {}
    for path in paths:
        settings,version=backend.read(path,active)
        c=settings.get("connection",{}); native=value(c,"type")
        if native not in EXTRA_PROFILE_TYPES[kind]:continue
        uid=value(c,"uuid")
        require(type(uid) is str and UUID.fullmatch(uid),"INVALID PROFILE ID")
        if native in PROFILE_TYPES and quarantine_state(settings,summarize(settings,version,path,path in active,backend.owner),receipts.get(uid),backend):continue
        matched.add(path)
        rows.append({"id":uid,"name":label(value(c,"id","")),"nativeType":native,"active":path in active})
    devices=backend.extra_devices(kind,matched)
    rows.sort(key=lambda row:(not row["active"],row["name"].casefold(),row["id"]))
    return {"ok":True,"type":kind,"devices":devices,"savedProfiles":rows,"notice":"READ-ONLY NETWORKMANAGER INVENTORY"}



def virtual_parent_choices(backend,paths,active):
    # Explicit Gear request only. Preserve identity and version, not settings
    # or secrets. Hidden/quarantined profiles cannot be picked as parents.
    out=list(getattr(backend,"virtual_parent_devices",lambda:[])())
    receipts=trash_rows(backend)
    for path in paths:
        doc,version=backend.read(path,active)
        c=doc.get("connection",{});uid=value(c,"uuid");kind=value(c,"type")
        if type(uid) is not str or not UUID.fullmatch(uid) or kind not in virtual_link.TUNNEL_PARENTS:continue
        if marker(doc) or uid in receipts:continue
        out.append({"id":uid,"label":label(value(c,"id",""))+" // "+kind,"kind":"profile","path":path,"nativeType":kind,"version":str(version)})
    return sorted(out,key=lambda r:(r["kind"],r["label"].casefold(),r["id"],r["path"]))

def local_permission():
    return "user:"+pwd.getpwuid(os.getuid()).pw_name+":"

def vpn_candidate(settings):
    """Only actual saved NetworkManager VPN profiles can be secondaries."""
    c=settings.get("connection",{})
    uid=value(c,"uuid")
    if value(c,"type")!="vpn" or not isinstance(uid,str) or not UUID.fullmatch(uid):
        return None
    return {"id":uid,"name":label(value(c,"id",""))}


def unique_vpn_candidates(rows):
    # A duplicate UUID is an ambiguous profile receipt, never choose by name.
    counts={}
    for row in rows:counts[row["id"]]=counts.get(row["id"],0)+1
    return sorted((r for r in rows if counts[r["id"]]==1),key=lambda r:(r["name"].casefold(),r["id"]))


def general_summary(settings):
    c=settings["connection"]
    acl=value(c,"permissions",[])
    secondary=value(c,"secondaries",[])
    return {"allUsers":not acl,"allUsersEditable":not acl or acl==[local_permission()],
            "vpnEnabled":bool(secondary),"vpnId":secondary[0] if len(secondary)==1 else "",
            "vpnEditable":len(secondary)<=1,"vpnCount":len(secondary),
            "zone":value(c,"zone","") or "","metered":value(c,"metered",0),
            "autoconnectRetries":value(c,"autoconnect-retries",-1)}

def mac_read(group,key):
    raw=value(group,key,[])
    return ":".join("%02X"%b for b in raw) if isinstance(raw,(bytes,list,tuple)) and len(raw)==6 and all(type(b) is int and 0<=b<=255 for b in raw) else ""

WIFI_MODES={"infrastructure","adhoc","ap","mesh"}
WIFI_CLONED_MAC={"preserve","permanent","random","stable","stable-ssid"}
WIFI_CHANNELS={band:[n for n in range(1,234) if NM.utils_wifi_is_channel_valid(n,band)] for band in ("bg","a","6GHz")}
WIFI_CHANNELS={band:channels for band,channels in WIFI_CHANNELS.items() if channels}

def ssid_text(raw):
    try:
        text=bytes(raw).decode("utf-8")
        return text if 1<=len(bytes(raw))<=32 and label(text)==text else None
    except (ValueError,TypeError,UnicodeError):return None

def wifi_mac(text):
    if type(text) is not str or not re.fullmatch(r"(?:[0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}",text):return False
    raw=bytes.fromhex(text.replace(":",""))
    return raw!=b"\0"*6 and not raw[0]&1

def wifi_interface(text):
    return type(text) is str and bool(re.fullmatch(r"[A-Za-z0-9_.-]{1,15}",text)) and text not in {".",".."}

def wifi_link_summary(settings):
    g=settings.get("802-11-wireless",{})
    text=ssid_text(value(g,"ssid",[]))
    cloned=value(g,"assigned-mac-address","") or mac_read(g,"cloned-mac-address")
    if wifi_mac(cloned):cloned=cloned.upper()
    fields=["mode","band","channel","bssid","interfaceName","macAddress","clonedMac","hidden","mtu"] if g else []
    if text is not None:fields.append("ssid")
    return {"mode":value(g,"mode","infrastructure") or "infrastructure","band":value(g,"band","") or "",
            "channel":value(g,"channel",0),"hidden":value(g,"hidden",False),"mtu":value(g,"mtu",0),
            "bssid":mac_read(g,"bssid"),"macAddress":mac_read(g,"mac-address"),"clonedMac":cloned,
            "ssid":text or "","ssidEditable":text is not None,"editableFields":fields,
            "bandChannels":WIFI_CHANNELS}

def edit_wifi_link(settings,draft,wifi_devices):
    g=settings["802-11-wireless"];c=settings["connection"];before=wifi_link_summary(settings)
    require(isinstance(draft,dict) and bool(draft) and set(draft)<=set(before["editableFields"]),"INAPPLICABLE OR ADVANCED WI-FI LINK SETTINGS")
    band=draft.get("band",before["band"]);channel=draft.get("channel",before["channel"])
    if "band" in draft or "channel" in draft:
        require(type(band) is str and (band=="" or band in WIFI_CHANNELS),"INVALID OR UNSUPPORTED WI-FI BAND")
        require(exact_int(channel,0,233) and (channel==0 or channel in WIFI_CHANNELS.get(band,[])),"CHANNEL REQUIRES A VALID EXPLICIT BAND")
    if "ssid" in draft:
        ssid=draft["ssid"]
        try:raw=ssid.encode("utf-8") if type(ssid) is str else b""
        except UnicodeError:raw=b""
        require(ssid_text(raw)==ssid and bool(raw),"SSID MUST BE 1–32 UTF-8 BYTES")
        g["ssid"]=GLib.Variant("ay",raw)
    if "mode" in draft:
        require(type(draft["mode"]) is str and draft["mode"] in WIFI_MODES,"INVALID WI-FI MODE")
        g["mode"]=GLib.Variant("s",draft["mode"])
    if "band" in draft:
        if band:g["band"]=GLib.Variant("s",band)
        else:g.pop("band",None)
    if "channel" in draft:g["channel"]=GLib.Variant("u",channel)
    if "mode" in draft or "bssid" in draft:
        require(draft.get("mode",before["mode"])=="infrastructure" or not draft.get("bssid",before["bssid"]),"CLEAR CLIENT BSSID BEFORE SWITCHING WI-FI MODE")
    if "bssid" in draft:
        target=draft["bssid"]
        require(target=="" or wifi_mac(target),"INVALID UNICAST BSSID")
        if target:g["bssid"]=GLib.Variant("ay",bytes.fromhex(target.replace(":","")))
        else:g.pop("bssid",None)
    if "interfaceName" in draft or "macAddress" in draft:
        require(set(draft)>={"interfaceName","macAddress"},"DEVICE BINDING NEEDS EXACT INTERFACE AND MAC PAIR")
        interface=draft["interfaceName"];mac=draft["macAddress"]
        if interface:
            matches=[r for r in wifi_devices if r.get("name")==interface and r.get("managed",r.get("ready")) is True]
            require(wifi_interface(interface) and len(matches)==1 and type(mac) is str and mac==matches[0].get("permanentMac","") and (not mac or wifi_mac(mac)),"SELECT EXACT OBSERVED MANAGED WI-FI DEVICE")
            c["interface-name"]=GLib.Variant("s",interface)
            if mac:g["mac-address"]=GLib.Variant("ay",bytes.fromhex(mac.replace(":","")))
            else:g.pop("mac-address",None)
        else:
            require(interface=="" and mac=="","ANY DEVICE CLEARS ONLY THE DEVICE BINDING")
            c.pop("interface-name",None);g.pop("mac-address",None)
    if "clonedMac" in draft:
        target=draft["clonedMac"]
        require(type(target) is str and (target=="" or target in WIFI_CLONED_MAC or wifi_mac(target)),"INVALID CLONED MAC POLICY")
        # The modern string takes precedence; never leave stale legacy bytes.
        g.pop("cloned-mac-address",None)
        if target:g["assigned-mac-address"]=GLib.Variant("s",target.upper() if wifi_mac(target) else target)
        else:g.pop("assigned-mac-address",None)
    if "hidden" in draft:
        require(type(draft["hidden"]) is bool,"INVALID HIDDEN WI-FI SETTING")
        g["hidden"]=GLib.Variant("b",draft["hidden"])
    if "mtu" in draft:
        require(exact_int(draft["mtu"],0,65535),"INVALID WI-FI MTU")
        g["mtu"]=GLib.Variant("u",draft["mtu"])

def link_summary(settings):
    kind=value(settings["connection"],"type")
    group=settings.get(kind,{})
    common={"type":PROFILE_TYPES[kind],"interfaceName":value(settings["connection"],"interface-name","") or ""}
    if kind=="802-11-wireless":
        common.update(wifi_link_summary(settings))
    elif kind=="802-3-ethernet":
        common.update(wired_link.summary(settings))
    elif kind=="infiniband":
        common.update(ib_link.summary(settings))
    elif kind=="bond":
        common.update(bond_link.summary(settings))
    elif kind=="bridge":
        common.update(bridge_link.summary(settings))
    elif kind=="team":
        common.update(team_link.summary(settings))
    elif kind in {"ip-tunnel","vlan"}:
        common.update(virtual_link.summary(settings))
    elif kind=="macsec":
        common.update(editableFields=[])
    elif kind=="wireguard":
        common.update(wg_link.summary(settings))
    else:
        common.update(deviceAddress=mac_read(group,"bdaddr"),networkType=value(group,"type","") or "",
                      editableFields=[])
    return common

def safe_pac_url(url):
    if type(url) is not str or not 1<=len(url)<=1024 or any(c.isspace() or unicodedata.category(c) in {"Cc","Cf"} for c in url):
        return False
    try:
        parsed=urlsplit(url)
        return parsed.scheme in {"http","https"} and bool(parsed.hostname) and parsed.username is None and parsed.password is None and not parsed.query and not parsed.fragment and (parsed.port is None or 1<=parsed.port<=65535)
    except ValueError:
        return False

def valid_pac_text(script):
    if type(script) is not str or "\x00" in script:return False
    try:return len(script.encode("utf-8"))<=MAX_PAC_SCRIPT
    except UnicodeError:return False

def proxy_summary(settings):
    g=settings.get("proxy",{})
    url=value(g,"pac-url","") or ""
    script=value(g,"pac-script","") or ""
    method=value(g,"method",0)
    supported=method in {0,1}
    return {"method":method,"browserOnly":bool(value(g,"browser-only",False)),
            "pacUrl":url if safe_pac_url(url) else "",
            "pacUrlConfigured":bool(url),"pacUrlEditable":supported and (not url or safe_pac_url(url)),
            "pacScriptConfigured":bool(script),"pacScriptEditable":supported and valid_pac_text(script),
            "editable":supported}

def proxy_details(settings,row):
    # Only the explicitly selected, still-version-matching profile receives
    # script source. Never put this in the profile inventory or edit receipt.
    proxy=proxy_summary(settings)
    script=value(settings.get("proxy",{}),"pac-script","") or ""
    return {"id":row["id"],"version":row["version"],**proxy,
            "pacScript":script if proxy["pacScriptEditable"] else None}

def proxy_raw_projection(settings):
    g=settings.get("proxy",{})
    return (value(g,"method",0),bool(value(g,"browser-only",False)),value(g,"pac-url","") or "",value(g,"pac-script","") or "")

# Bounded, settings-only EAP owner. Only the explicit enterprise action can
# introduce or replace credentials. GetSettings is our non-secret readback;
# never expose embedded keys, certificate bytes, token PINs or stored passwords.
EAP_METHODS=("md5","tls","pwd","fast","ttls","peap")
EAP_TUNNELS={"ttls","peap","fast"}
EAP_CERT_METHODS=EAP_TUNNELS|{"tls"}
EAP_PHASE2={
    "ttls":{"auth":["pap","chap","mschap","mschapv2"],"eap":["md5","mschapv2","gtc"]},
    "peap":{"auth":["mschapv2","gtc"],"eap":[]},
    "fast":{"auth":["mschapv2","gtc"],"eap":[]},
}
EAP_SECRET_FIELDS={"password","password-raw","private-key-password","phase2-private-key-password",
                   "ca-cert-password","phase2-ca-cert-password","client-cert-password",
                   "phase2-client-cert-password","pin"}
EAP_CREDENTIAL_GROUPS=PERSONAL_SETTINGS|{"802-3-ethernet","802-1x","dcb"}
def eap_groups(settings):
    return EAP_CREDENTIAL_GROUPS|{"macsec"} if value(settings.get("connection",{}),"type")=="macsec" else EAP_CREDENTIAL_GROUPS
EAP_DRAFT_KEYS={"enabled","method","identity","anonymousIdentity","phase2Auth","phase2Eap",
    "systemCaCerts","domainSuffixMatch","caCertPath","clientCertPath","privateKeyPath",
    "privateKeyPassword","pacFile","fastProvisioning","password","confirmReplaceSecurity",
    "confirmDisable","replacementSecurity","macsecUseEap","domainMatch"}

def eap_text(raw, max_length=256, empty=False):
    return type(raw) is str and len(raw.encode("utf-8"))<=max_length and (empty or bool(raw.strip())) and not any(unicodedata.category(c) in {"Cc","Cf","Cs"} for c in raw)

def eap_domain(raw,empty=False):
    if not eap_text(raw,1024,empty):return False
    if not raw:return empty
    return all(len(domain)<=253 and len(domain.split("."))>=2 and
        all(re.fullmatch(r"[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?",part) for part in domain.split("."))
        for domain in raw.split(";"))

def eap_file_path(group,key):
    raw=value(group,key,[])
    if not isinstance(raw,(bytes,list,tuple)):return ""
    try:
        data=bytes(raw)
        if not data.startswith(b"file://") or not data.endswith(b"\x00"):return ""
        path=data[7:-1].decode("utf-8")
        return path if os.path.isabs(path) and eap_text(path,4096) else ""
    except (ValueError,TypeError,UnicodeError):return ""

def eap_local_file(path):
    require(eap_text(path,4096) and os.path.isabs(path),"SELECT AN EXACT LOCAL CERTIFICATE OR KEY FILE")
    try:
        path=os.path.realpath(path)
        require(os.path.isfile(path) and 0<os.path.getsize(path)<=16*1024*1024 and eap_text(path,4096),
                "LOCAL CERTIFICATE OR KEY FILE NOT AVAILABLE")
        return path
    except OSError:raise Refused("LOCAL CERTIFICATE OR KEY FILE NOT AVAILABLE")

def eap_cert_set(group,field,path,password=None):
    # Installed libnm verifies the explicitly chosen file's format and emits
    # its exact typed path encoding. Never serialize private key bytes.
    path=eap_local_file(path)
    setting=NM.Setting8021x.new()
    scheme=NM.Setting8021xCKScheme.PATH;fmt=NM.Setting8021xCKFormat.UNKNOWN
    try:
        if field=="private-key":
            require(setting.set_private_key(path,password or "",scheme,fmt),"INVALID CLIENT PRIVATE KEY OR PASSWORD")
        elif field=="client-cert":
            require(setting.set_client_cert(path,scheme,fmt),"INVALID CLIENT CERTIFICATE")
        else:
            require(setting.set_ca_cert(path,scheme,fmt),"INVALID CA CERTIFICATE")
    except (GLib.Error,TypeError,ValueError):raise Refused("CERTIFICATE OR KEY VALIDATION REFUSED")
    data=setting.get_property(field)
    require(isinstance(data,GLib.Bytes) and data.get_data().startswith(b"file://"),
            "CERTIFICATE OR KEY PATH SCHEME REQUIRED")
    group[field]=GLib.Variant("ay",data.get_data())
    # PKCS#12 native setter may establish the client certificate as the same
    # container. Preserve that exact native relationship if present.
    if field=="private-key":
        linked=setting.get_property("client-cert")
        if isinstance(linked,GLib.Bytes) and linked.get_data():
            require(linked.get_data().startswith(b"file://"),"CLIENT CERTIFICATE PATH SCHEME REQUIRED")
            group["client-cert"]=GLib.Variant("ay",linked.get_data())

def eap_secret_allowed(settings,field):
    g=settings.get("802-1x",{})
    if not set(settings)<=eap_groups(settings) or value(g,field+"-flags",0)!=0:return False
    if any(value(g,key+"-flags",0)!=0 for key in EAP_SECRET_FIELDS if key!=field):return False
    # Avoid credentials sharing a profile with another actual secret owner.
    if any(key in g for key in EAP_SECRET_FIELDS if key!=field):return False
    if any(value(g,key,[]) for key in ("phase2-private-key","phase2-client-cert","phase2-ca-cert")):return False
    return True

def enterprise_summary(settings):
    kind=value(settings.get("connection",{}),"type")
    sec=settings.get("802-11-wireless-security",{})
    wifi=kind=="802-11-wireless"
    macsec=kind=="macsec"
    applicable=kind in {"802-11-wireless","802-3-ethernet","macsec"}
    methods=list(EAP_METHODS[1:] if macsec or wifi and value(sec,"key-mgmt","none")!="ieee8021x" else EAP_METHODS) if applicable else []
    g=settings.get("802-1x",{})
    enabled="802-1x" in settings
    configured=value(g,"eap",[])
    method=configured[0] if len(configured)==1 and type(configured[0]) is str else ""
    key_mgmt=value(sec,"key-mgmt","none")
    reason=""
    if not applicable:reason="802.1X NOT APPLICABLE"
    elif macsec and not macsec_link.summary(settings).get("modeEditable"):reason="MACSEC CREDENTIAL OWNER OR ADVANCED SETTINGS REQUIRE ADVANCED EDITOR"
    elif wifi and value(settings.get(kind,{}),"mode","infrastructure") not in {"","infrastructure"}:reason="ENTERPRISE WI-FI REQUIRES INFRASTRUCTURE MODE"
    elif enabled and (method not in methods or wifi and key_mgmt not in {"wpa-eap","ieee8021x"}):
        reason="MULTIPLE OR ADVANCED EAP MODES REQUIRE ADVANCED EDITOR"
    elif enabled and any(value(g,k,[]) and not eap_file_path(g,k) for k in ("ca-cert","client-cert","private-key","phase2-client-cert","phase2-private-key","phase2-ca-cert")):
        reason="EMBEDDED OR TOKEN CERTIFICATES REQUIRE ADVANCED EDITOR"
    elif enabled and (value(g,"optional",False) or value(g,"phase1-auth-flags",0)&(8|32|64)):
        reason="ADVANCED OPTIONAL AUTHENTICATION OR TLS TIME POLICY REQUIRES ADVANCED EDITOR"
    elif enabled and method in EAP_TUNNELS:
        options=EAP_PHASE2[method]
        a=value(g,"phase2-auth","") or "";b=value(g,"phase2-autheap","") or ""
        if (a and a not in options["auth"]) or (b and b not in options["eap"]) or (a and b):
            reason="ADVANCED INNER AUTHENTICATION REQUIRES ADVANCED EDITOR"
    elif enabled and method=="tls" and any(value(g,key,[]) for key in ("phase2-private-key","phase2-client-cert")):
        reason="ADVANCED INNER CERTIFICATE REQUIRES ADVANCED EDITOR"
    def read_text(key,maximum=256):
        raw=value(g,key,"") or ""
        return raw if eap_text(raw,maximum,True) else ""
    return {"enabled":enabled,"editable":applicable and not bool(reason),"reason":reason,
        "availableMethods":methods,"method":method,"identity":read_text("identity"),"anonymousIdentity":read_text("anonymous-identity"),
        "phase2Auth":read_text("phase2-auth"),"phase2Eap":read_text("phase2-autheap"),"phase2Options":EAP_PHASE2,
        "systemCaCerts":bool(value(g,"system-ca-certs",False)),
        "domainSuffixMatch":read_text("domain-suffix-match",1024),"domainMatch":read_text("domain-match",1024),
        "caCertConfigured":bool(value(g,"ca-cert",[]) or value(g,"ca-path","")),
        "clientCertConfigured":bool(value(g,"client-cert",[])),"privateKeyConfigured":bool(value(g,"private-key",[])),
        "pacConfigured":bool(value(g,"pac-file","")),"fastProvisioning":read_text("phase1-fast-provisioning"),
        "passwordEditable":applicable and not bool(reason) and (not enabled or method!="tls" and eap_secret_allowed(settings,"password")),
        "privateKeyPasswordEditable":applicable and not bool(reason) and (not enabled or method=="tls") and eap_secret_allowed(settings,"private-key-password")}

WIFI_SECURITY_MODES=("none","leap","dynamic-wep","wpa-psk","wpa-eap","sae","owe")
WIFI_SEC_GROUP="802-11-wireless-security"
WIFI_SECRET_FIELDS={"psk","leap-password","wep-key0","wep-key1","wep-key2","wep-key3"}
WIFI_SECURITY_FLAGS={"psk-flags","leap-password-flags","wep-key-flags"}
WIFI_REPLACEMENT_FIELDS={"key-mgmt","auth-alg","proto","pairwise","group","pmf","wps-method",
                         "leap-username"}|WIFI_SECURITY_FLAGS

def wifi_security_summary(settings):
    if value(settings.get("connection",{}),"type")!="802-11-wireless":return None
    sec=settings.get(WIFI_SEC_GROUP,{})
    key=value(sec,"key-mgmt","none")
    auth=value(sec,"auth-alg","")
    mode=("none" if not sec and "802-1x" not in settings else
          "leap" if key=="ieee8021x" and auth=="leap" and "802-1x" not in settings else
          "dynamic-wep" if key=="ieee8021x" and "802-1x" in settings and auth!="leap" else
          key if key in {"wpa-psk","sae","owe","wpa-eap"} and ("802-1x" in settings)==(key=="wpa-eap") else "unsupported")
    reason=""
    if mode=="unsupported":reason="ADVANCED OR STATIC WEP SECURITY REQUIRES ADVANCED EDITOR"
    elif value(settings.get("802-11-wireless",{}),"mode","infrastructure") not in {"","infrastructure"}:
        reason="WI-FI SECURITY EDITOR REQUIRES INFRASTRUCTURE MODE"
    elif not set(settings)<=eap_groups(settings):reason="OTHER CREDENTIAL OWNERS REQUIRE ADVANCED EDITOR"
    elif any(value(sec,k,0)!=0 for k in WIFI_SECURITY_FLAGS) or any(value(settings.get("802-1x",{}),k+"-flags",0)!=0 for k in EAP_SECRET_FIELDS):
        reason="AGENT-OWNED OR NON-SYSTEM-SAVED SECRET REQUIRES ADVANCED EDITOR"
    elif mode in {"wpa-eap","dynamic-wep"} and not enterprise_summary(settings)["editable"]:
        reason=enterprise_summary(settings)["reason"]
    identity=value(sec,"leap-username","") if mode=="leap" else ""
    return {"mode":mode,"editable":not bool(reason),"reason":reason,
            "identity":identity if eap_text(identity,256,True) else ""}

def compile_wifi_security(settings,draft):
    require(isinstance(draft,dict) and set(draft)<={"mode","identity","password","enterprise","confirmReplace"} and draft.get("mode") in WIFI_SECURITY_MODES,
            "INVALID WI-FI SECURITY DRAFT")
    info=wifi_security_summary(settings)
    require(info is not None and info["editable"],(info or {}).get("reason") or "WI-FI SECURITY NOT EDITABLE")
    mode=draft["mode"];changed=mode!=info["mode"]
    require(not changed or draft.get("confirmReplace") is True,"CONFIRM REPLACING THIS PROFILE SECURITY")
    old=settings.get(WIFI_SEC_GROUP,{})
    require(not any(k in old for k in WIFI_SECRET_FIELDS) and not any(k in settings.get("802-1x",{}) for k in EAP_SECRET_FIELDS),
            "UNEXPECTED STORED SECRET IN SETTINGS // REFRESH")
    if changed:
        require(set(old)<=WIFI_REPLACEMENT_FIELDS,"ADVANCED WI-FI SECURITY SETTINGS REQUIRE ADVANCED EDITOR")
        settings.pop(WIFI_SEC_GROUP,None)
        settings.pop("802-1x",None)
    if mode in {"wpa-eap","dynamic-wep"}:
        require(set(draft)<={"mode","enterprise","confirmReplace"} and isinstance(draft.get("enterprise"),dict),"ENTER EAP SETTINGS")
        key="wpa-eap" if mode=="wpa-eap" else "ieee8021x"
        if changed:settings[WIFI_SEC_GROUP]={"key-mgmt":GLib.Variant("s",key)}
        e=dict(draft["enterprise"])
        require(e.get("enabled") is True,"ENTER EAP SETTINGS")
        if changed:e["confirmReplaceSecurity"]=True
        return compile_enterprise(settings,e,wifi_key_mgmt=key)
    require("enterprise" not in draft,"EAP SETTINGS NOT USED")
    if mode=="none":
        require(not(set(draft)&{"identity","password"}),"PASSWORD NOT USED FOR OPEN SECURITY")
        settings.pop(WIFI_SEC_GROUP,None)
    elif mode=="leap":
        g=settings.setdefault(WIFI_SEC_GROUP,{})
        g["key-mgmt"]=GLib.Variant("s","ieee8021x");g["auth-alg"]=GLib.Variant("s","leap")
        if "identity" in draft:
            require(eap_text(draft["identity"]),"ENTER LEAP USERNAME")
            g["leap-username"]=GLib.Variant("s",draft["identity"])
        require(eap_text(value(g,"leap-username","")),"ENTER LEAP USERNAME")
        if "password" in draft:
            require(eap_text(draft["password"],1024),"ENTER LEAP PASSWORD")
            g["leap-password"]=GLib.Variant("s",draft["password"])
        else:require(not changed,"ENTER NEW LEAP PASSWORD")
    else:
        require("identity" not in draft,"USERNAME NOT USED")
        g=settings.setdefault(WIFI_SEC_GROUP,{})
        g["key-mgmt"]=GLib.Variant("s",mode)
        if mode in {"wpa-psk","sae"}:
            if "password" in draft:
                valid_password(mode,draft["password"]);g["psk"]=GLib.Variant("s",draft["password"])
            else:require(not changed,"ENTER NEW WI-FI PASSWORD")
        else:require("password" not in draft,"PASSWORD NOT USED FOR ENHANCED OPEN")
    variant=encode(settings)
    try:
        connection=NM.SimpleConnection.new_from_dbus(variant)
        require(connection.verify() and ("password" not in draft or connection.verify_secrets()),"NETWORKMANAGER SECURITY VALIDATION REFUSED")
    except GLib.Error:raise Refused("NETWORKMANAGER SECURITY VALIDATION REFUSED")
    return variant


def security_summary(settings):
    c=settings["connection"]
    kind=value(c,"type")
    sec=settings.get("802-11-wireless-security",{})
    return {"keyManagement":("macsec-eap" if macsec_link.mode(settings.get("macsec",{}))==1 else "macsec-psk") if kind=="macsec" else value(sec,"key-mgmt","none"),
            "passwordEditable":password_editable(settings),"enterpriseConfigured":"802-1x" in settings,
            "enterprise":enterprise_summary(settings),"wifi":wifi_security_summary(settings),
            "applicable":kind in {"802-11-wireless","802-3-ethernet","macsec"}}

def compile_enterprise(settings,draft,*,wifi_key_mgmt="wpa-eap"):
    require(isinstance(draft,dict) and set(draft)<=EAP_DRAFT_KEYS and type(draft.get("enabled")) is bool,
            "INVALID ENTERPRISE SECURITY DRAFT")
    info=enterprise_summary(settings)
    require(info["editable"],info["reason"] or "ENTERPRISE PROFILE IS NOT EDITABLE")
    kind=value(settings["connection"],"type")
    wifi=kind=="802-11-wireless"
    if kind=="macsec":
        require(draft["enabled"] is True,"MACSEC EAP REQUIRES 802.1X; CHOOSE PSK REPLACEMENT")
        if macsec_link.mode(settings["macsec"])==0:
            require(draft.get("macsecUseEap") is True and draft.get("confirmReplaceSecurity") is True,"CONFIRM MACSEC PSK TO EAP REPLACEMENT")
            try:macsec_link.eap_transition(settings)
            except macsec_link.MacsecRefused as exc:raise Refused(str(exc))
    else:require("macsecUseEap" not in draft,"MACSEC MODE NOT APPLICABLE")
    previous=info["enabled"]
    old=settings.get("802-1x",{})
    require(not any(k in old for k in EAP_SECRET_FIELDS),"UNEXPECTED STORED SECRET IN SETTINGS // REFRESH")
    if not draft["enabled"]:
        require(previous and draft.get("confirmDisable") is True,"CONFIRM DISABLING EXISTING 802.1X")
        require(set(draft)<={"enabled","confirmDisable","replacementSecurity","password"},"INVALID DISABLE DRAFT")
        settings.pop("802-1x",None)
        if wifi:
            replacement=draft.get("replacementSecurity")
            require(replacement in {"open","owe","wpa-psk","sae"},"SELECT EXPLICIT REPLACEMENT WI-FI SECURITY")
            require(set(settings)<=eap_groups(settings),"OTHER CREDENTIAL OWNERS REQUIRE ADVANCED EDITOR")
            if replacement in {"wpa-psk","sae"}:valid_password(replacement,draft.get("password"))
            else:require("password" not in draft,"PASSWORD NOT USED FOR THIS SECURITY")
            if replacement=="open":settings.pop("802-11-wireless-security",None)
            else:
                settings["802-11-wireless-security"]={"key-mgmt":GLib.Variant("s",replacement)}
                if replacement in {"wpa-psk","sae"}:settings["802-11-wireless-security"]["psk"]=GLib.Variant("s",draft["password"])
        else:require(set(draft)<={"enabled","confirmDisable"},"REPLACEMENT SECURITY NOT APPLICABLE TO ETHERNET")
    else:
        require("replacementSecurity" not in draft and "confirmDisable" not in draft,"INVALID ENABLE DRAFT")
        method=draft.get("method",info["method"])
        require(method in info["availableMethods"],"SELECT SUPPORTED EAP METHOD FOR THIS CONNECTION")
        replacement=previous and method!=info["method"]
        if replacement or wifi and not previous:
            require(draft.get("confirmReplaceSecurity") is True,"CONFIRM REPLACING EXISTING SECURITY METHOD")
            require(set(settings)<=eap_groups(settings),"OTHER CREDENTIAL OWNERS REQUIRE ADVANCED EDITOR")
        if wifi and not previous:
            settings["802-11-wireless-security"]={"key-mgmt":GLib.Variant("s",wifi_key_mgmt)}
        # Only an explicitly approved method replacement removes old method
        # settings. Same-method editing keeps every untouched existing property.
        g={} if not previous or replacement else dict(old)
        g["eap"]=GLib.Variant("as",[method])
        settings["802-1x"]=g
        for ui,nm in (("identity","identity"),("anonymousIdentity","anonymous-identity")):
            if ui in draft:
                raw=draft[ui];require(eap_text(raw,256,ui=="anonymousIdentity"),"INVALID EAP IDENTITY")
                if raw:g[nm]=GLib.Variant("s",raw)
                else:g.pop(nm,None)
        require(eap_text(value(g,"identity","")),"ENTER EAP IDENTITY")
        certificate=method in EAP_CERT_METHODS
        cert_inputs={"systemCaCerts","domainSuffixMatch","domainMatch","caCertPath","clientCertPath","privateKeyPath","privateKeyPassword"}
        require(certificate or not(set(draft)&cert_inputs),"CERTIFICATE SETTINGS NOT USED BY SELECTED EAP METHOD")
        if certificate:
            if "systemCaCerts" in draft:
                require(type(draft["systemCaCerts"]) is bool,"INVALID SYSTEM CA TRUST")
                g["system-ca-certs"]=GLib.Variant("b",draft["systemCaCerts"])
            if "domainSuffixMatch" in draft:
                raw=draft["domainSuffixMatch"];require(eap_domain(raw,True),"INVALID SERVER DOMAIN SUFFIX")
                if raw:g["domain-suffix-match"]=GLib.Variant("s",raw)
                else:g.pop("domain-suffix-match",None)
            if "domainMatch" in draft:
                raw=draft["domainMatch"];require(eap_domain(raw,True),"INVALID SERVER DOMAIN")
                if raw:g["domain-match"]=GLib.Variant("s",raw)
                else:g.pop("domain-match",None)
            if "caCertPath" in draft:
                if draft["caCertPath"]=="":g.pop("ca-cert",None)
                else:eap_cert_set(g,"ca-cert",draft["caCertPath"])
            require(value(g,"system-ca-certs",False) or bool(value(g,"ca-cert",[]) or value(g,"ca-path","")),
                    "SERVER CA VALIDATION REQUIRED")
            require(any(eap_domain(value(g,k,"")) for k in ("domain-match","domain-suffix-match")),
                    "SERVER DOMAIN VALIDATION REQUIRED")
        if method=="tls":
            require("password" not in draft,"EAP TLS USES THE CLIENT KEY PASSWORD")
            if "clientCertPath" in draft:eap_cert_set(g,"client-cert",draft["clientCertPath"])
            if "privateKeyPassword" in draft:
                require(eap_text(draft["privateKeyPassword"],1024,True) and eap_secret_allowed(settings,"private-key-password"),
                        "PRIVATE KEY CREDENTIAL IS NOT SYSTEM-SAVED OR EDITABLE")
            if "privateKeyPath" in draft:
                require(not previous or replacement or "privateKeyPassword" in draft,
                        "ENTER OR EXPLICITLY CLEAR PASSWORD FOR REPLACEMENT CLIENT KEY")
                eap_cert_set(g,"private-key",draft["privateKeyPath"],draft.get("privateKeyPassword"))
            elif "privateKeyPassword" in draft:
                path=eap_file_path(g,"private-key")
                require(bool(path),"SELECT EXACT CLIENT PRIVATE KEY")
                eap_cert_set(g,"private-key",path,draft["privateKeyPassword"])
            if "privateKeyPassword" in draft:g["private-key-password"]=GLib.Variant("s",draft["privateKeyPassword"])
            require(bool(value(g,"client-cert",[]) and value(g,"private-key",[])),"SELECT CLIENT CERTIFICATE AND PRIVATE KEY")
        else:
            require(not(set(draft)&{"clientCertPath","privateKeyPath","privateKeyPassword"}),"CLIENT KEY NOT USED BY SELECTED EAP METHOD")
            if "password" in draft:
                require(eap_text(draft["password"],1024) and eap_secret_allowed(settings,"password"),"EAP PASSWORD IS NOT SYSTEM-SAVED OR EDITABLE")
                g["password"]=GLib.Variant("s",draft["password"])
            elif not previous or replacement:
                raise Refused("ENTER NEW EAP PASSWORD")
        if method in EAP_TUNNELS:
            if "phase2Auth" in draft or "phase2Eap" in draft:
                a=draft.get("phase2Auth","");b=draft.get("phase2Eap","")
                require(type(a) is str and type(b) is str and not(a and b),"SELECT ONE INNER AUTHENTICATION METHOD")
                for raw,key in ((a,"phase2-auth"),(b,"phase2-autheap")):
                    if raw:g[key]=GLib.Variant("s",raw)
                    else:g.pop(key,None)
            a=value(g,"phase2-auth","") or "";b=value(g,"phase2-autheap","") or ""
            supported=EAP_PHASE2[method]
            require((a in supported["auth"] and not b) or (b in supported["eap"] and not a),"SELECT SUPPORTED INNER AUTHENTICATION METHOD")
        else:require(not(set(draft)&{"phase2Auth","phase2Eap"}),"INNER AUTHENTICATION NOT USED")
        if method=="fast":
            if "fastProvisioning" in draft:
                require(draft["fastProvisioning"] in {"0","2"},"ONLY AUTHENTICATED FAST PROVISIONING IS ALLOWED")
                g["phase1-fast-provisioning"]=GLib.Variant("s",draft["fastProvisioning"])
            if "pacFile" in draft:
                path=eap_local_file(draft["pacFile"])
                g["pac-file"]=GLib.Variant("s",path)
            provision=value(g,"phase1-fast-provisioning","0") or "0"
            require(provision in {"0","2"},"ONLY AUTHENTICATED FAST PROVISIONING IS ALLOWED")
            # NetworkManager creates its own supplicant PAC blob when
            # provisioning is enabled and no explicit file was selected.
            require(provision=="2" or bool(value(g,"pac-file","")),"SELECT EXISTING FAST PAC OR AUTHENTICATED PROVISIONING")
        else:require(not(set(draft)&{"fastProvisioning","pacFile"}),"FAST PROVISIONING NOT USED")
    variant=encode(settings)
    try:
        connection=NM.SimpleConnection.new_from_dbus(variant)
        require(connection.verify(),"NETWORKMANAGER ENTERPRISE VALIDATION REFUSED")
        if "password" in draft or "privateKeyPassword" in draft:
            require(connection.verify_secrets(),"NETWORKMANAGER ENTERPRISE CREDENTIAL VALIDATION REFUSED")
    except GLib.Error:raise Refused("NETWORKMANAGER ENTERPRISE VALIDATION REFUSED")
    return variant

DCB_SCALARS={"app-fcoe-flags":("u",0,7,0),"app-fip-flags":("u",0,7,0),"app-iscsi-flags":("u",0,7,0),
             "app-fcoe-priority":("i",-1,7,-1),"app-fip-priority":("i",-1,7,-1),"app-iscsi-priority":("i",-1,7,-1),
             "priority-flow-control-flags":("u",0,7,0),"priority-group-flags":("u",0,7,0)}
DCB_ARRAYS={"priority-bandwidth":100,"priority-flow-control":1,"priority-group-bandwidth":100,
            "priority-group-id":15,"priority-strict-bandwidth":1,"priority-traffic-class":7}
DCB_ROW_DEPENDENTS={
    "app-fcoe-flags":("app-fcoe-priority",),
    "app-iscsi-flags":("app-iscsi-priority",),
    "app-fip-flags":("app-fip-priority",),
    "priority-flow-control-flags":("priority-flow-control",),
    "priority-group-flags":("priority-group-id","priority-group-bandwidth","priority-bandwidth","priority-strict-bandwidth","priority-traffic-class")
}
DCB_PROPERTY_NAMES=set(DCB_SCALARS)|set(DCB_ARRAYS)|{"app-fcoe-mode"}
DCB_FLAGS={0,1,3,5,7} # libnm requires Enable for Advertise/Willing

def dcb_default(key):
    if key in DCB_SCALARS:return DCB_SCALARS[key][3]
    if key in DCB_ARRAYS:return [0]*8
    return "fabric"

def dcb_field_valid(key,val):
    if key in DCB_SCALARS:
        _,lo,hi,_=DCB_SCALARS[key]
        return exact_int(val,lo,hi) and (key not in DCB_ROW_DEPENDENTS or val in DCB_FLAGS)
    if key in DCB_ARRAYS:
        return type(val) is list and len(val)==8 and all(exact_int(i,0,DCB_ARRAYS[key]) for i in val) and (key!="priority-group-id" or all(i<=7 or i==15 for i in val))
    return key=="app-fcoe-mode" and type(val) is str and val in {"fabric","vn2vn"}

def dcb_summary(settings):
    applicable=value(settings["connection"],"type")=="802-3-ethernet"
    g=settings.get("dcb",{})
    fields={key:value(g,key,dcb_default(key)) for key in sorted(DCB_PROPERTY_NAMES)}
    fields["app-fcoe-mode"]=fields["app-fcoe-mode"] or "fabric"
    configured="dcb" in settings
    return {"applicable":applicable,"configured":configured,"enabled":configured,
            "editable":applicable and all(dcb_field_valid(key,val) for key,val in fields.items()),"fields":fields}

IP_OPTION_FIELDS={"neverDefault":("never-default","b",False),"mayFail":("may-fail","b",True),
                  "ignoreAutoRoutes":("ignore-auto-routes","b",False),"routeMetric":("route-metric","x",-1)}
def ip_options(settings,key):
    group=settings.get(key,{})
    return {"editable":key in settings, **{name:value(group,field,default) for name,(field,signature,default) in IP_OPTION_FIELDS.items()}}

def exact_int(value_,lo,hi):
    return type(value_) is int and lo<=value_<=hi

def edit_general(settings,draft,vpn_ids,zones):
    allowed={"allUsers","confirmAllUsers","vpnId","confirmVpn","zone","confirmZone","metered","autoconnectRetries"}
    require(isinstance(draft,dict) and bool(draft) and set(draft)<=allowed and any(k not in {"confirmAllUsers","confirmVpn","confirmZone"} for k in draft),"INVALID GENERAL SETTINGS")
    group=settings["connection"]
    before=general_summary(settings)
    if "allUsers" in draft:
        target=draft["allUsers"]
        require(type(target) is bool and before["allUsersEditable"],"EXISTING MULTI-USER PERMISSIONS REQUIRE ADVANCED EDITOR")
        require(not target or before["allUsers"] or draft.get("confirmAllUsers") is True,"CONFIRM ALL USERS NETWORK ACCESS")
        if target!=before["allUsers"]:group["permissions"]=GLib.Variant("as",[] if target else [local_permission()])
    if "vpnId" in draft:
        target=draft["vpnId"]
        require(type(target) is str and before["vpnEditable"],"EXISTING MULTIPLE VPN CONNECTIONS REQUIRE ADVANCED EDITOR")
        require(not before["vpnId"] or before["vpnId"] in vpn_ids or target==before["vpnId"],"EXISTING VPN SECONDARY NOT OBSERVED // USE ADVANCED EDITOR")
        require(not target or target==before["vpnId"] or target in vpn_ids,"SELECT AN EXACT SAVED VPN PROFILE")
        require(not target or target==before["vpnId"] or draft.get("confirmVpn") is True,"CONFIRM AUTOMATIC VPN CONNECTION")
        if target!=before["vpnId"]:group["secondaries"]=GLib.Variant("as",[target] if target else [])
    if "zone" in draft:
        target=draft["zone"]
        require(type(target) is str and (not target or target==before["zone"] or target in zones),"SELECT AN INSTALLED FIREWALL ZONE")
        require(target==before["zone"] or draft.get("confirmZone") is True,"CONFIRM FIREWALL ZONE CHANGE")
        if target!=before["zone"]:
            if target:group["zone"]=GLib.Variant("s",target)
            else:group.pop("zone",None)
    if "metered" in draft:
        require(exact_int(draft["metered"],0,2),"INVALID METERED SETTING")
        group["metered"]=GLib.Variant("i",draft["metered"])
    if "autoconnectRetries" in draft:
        require(exact_int(draft["autoconnectRetries"],-1,999),"INVALID AUTOCONNECT RETRIES")
        group["autoconnect-retries"]=GLib.Variant("i",draft["autoconnectRetries"])

def edit_link(settings,draft,wifi_devices=(),wired_devices=(),infiniband_devices=(),virtual_parents=()):
    kind=value(settings["connection"],"type")
    if kind=="802-11-wireless":return edit_wifi_link(settings,draft,wifi_devices)
    if kind=="802-3-ethernet":
        try: wired_link.edit(settings,draft,wired_devices)
        except wired_link.EthernetRefused as e:raise Refused(str(e))
        return
    if kind=="infiniband":
        try: ib_link.edit(settings,draft,infiniband_devices)
        except ib_link.InfinibandRefused as e:raise Refused(str(e))
        return
    if kind=="bond":
        try: bond_link.edit(settings,draft)
        except bond_link.BondRefused as e:raise Refused(str(e))
        return
    if kind=="team":
        try: team_link.edit(settings,draft)
        except team_link.TeamRefused as e:raise Refused(str(e))
        return
    if kind=="bridge":
        try: bridge_link.edit(settings,draft)
        except bridge_link.BridgeRefused as e:raise Refused(str(e))
        return
    if kind in {"ip-tunnel","vlan"}:
        try:virtual_link.edit(settings,draft,virtual_parents)
        except virtual_link.VirtualLinkRefused as e:raise Refused(str(e))
        return
    if kind=="wireguard":
        try: wg_link.edit(settings,draft)
        except wg_link.WireGuardRefused as exc:raise Refused(str(exc))
        return
    info=link_summary(settings)
    require(isinstance(draft,dict) and bool(draft) and set(draft)<=set(info["editableFields"]),"INAPPLICABLE OR ADVANCED LINK SETTINGS")
    g=settings[kind]
    for key,val in draft.items():
        if key in {"mtu","speed"}:
            require(exact_int(val,0,65535 if key=="mtu" else 1000000),"INVALID LINK NUMERIC SETTING")
            g[key]=GLib.Variant("u",val)
        elif key in {"hidden","autoNegotiate"}:
            require(type(val) is bool,"INVALID LINK SWITCH")
            g["auto-negotiate" if key=="autoNegotiate" else key]=GLib.Variant("b",val)
        elif key=="duplex":
            require(val in {"","half","full"},"INVALID DUPLEX")
            if val:g["duplex"]=GLib.Variant("s",val)
            else:g.pop("duplex",None)

def edit_proxy(settings,draft):
    require(isinstance(draft,dict) and bool(draft) and set(draft)<={"method","browserOnly","pacUrl","pacScript"} and proxy_summary(settings)["editable"],"ADVANCED PAC CONFIGURATION REQUIRES ADVANCED EDITOR")
    g=settings.setdefault("proxy",{})
    # Preserve the original raw PAC setting when another field is edited,
    # including a source that the inventory cannot safely display.
    old_method,old_browser,old_url,old_script=proxy_raw_projection(settings)
    method=draft.get("method",old_method)
    url=draft.get("pacUrl",old_url)
    script=draft.get("pacScript",old_script)
    browser=draft.get("browserOnly",old_browser)
    require(exact_int(method,0,1) and type(browser) is bool,"INVALID PROXY SETTINGS")
    if "pacUrl" in draft:require(url=="" or safe_pac_url(url),"INVALID PAC URL")
    if "pacScript" in draft:
        require(valid_pac_text(script),"PAC SCRIPT MUST BE VALID UTF-8 AND AT MOST 1 MiB")
        require(not script or "FindProxyForURL" in script,"PAC SCRIPT MUST CONTAIN FindProxyForURL")
    require(method==1 or not url and not script,"CLEAR PAC URL AND SCRIPT WHEN PROXY IS DISABLED")
    if "method" in draft:g["method"]=GLib.Variant("i",method)
    if "browserOnly" in draft:g["browser-only"]=GLib.Variant("b",browser)
    if "pacUrl" in draft:
        if url:g["pac-url"]=GLib.Variant("s",url)
        else:g.pop("pac-url",None)
    if "pacScript" in draft:
        if script:g["pac-script"]=GLib.Variant("s",script)
        else:g.pop("pac-script",None)
    # libnm verifies the stored setting; PA never evaluates JS or fetches URL.

def edit_dcb(settings,draft):
    before=dcb_summary(settings)
    require(before["applicable"] and isinstance(draft,dict) and bool(draft) and set(draft)<=DCB_PROPERTY_NAMES|{"enabled"},"DCB ONLY APPLIES TO ETHERNET")
    require("enabled" not in draft or type(draft["enabled"]) is bool,"INVALID DCB MASTER SWITCH")
    if draft.get("enabled") is False:
        require(set(draft)=={"enabled"},"DISABLE DCB WITHOUT OTHER DCB EDITS")
        # Explicit master off removes only the DCB setting as nm-connection-editor.
        settings.pop("dcb",None)
        return
    require(before["editable"],"ADVANCED DCB SETTINGS REQUIRE ADVANCED EDITOR")
    g=settings.setdefault("dcb",{})
    for key,val in draft.items():
        if key=="enabled":continue
        require(dcb_field_valid(key,val),"INVALID DCB FLAG, PRIORITY OR EIGHT-ELEMENT ARRAY")
        signature=DCB_SCALARS[key][0] if key in DCB_SCALARS else "au" if key in DCB_ARRAYS else "s"
        g[key]=GLib.Variant(signature,val)
    # Native verification rejects non-default disabled-row arrays/priorities.
    # An explicit row-off request resets only those dependent values; unknown
    # and every unrelated row are retained. Contradictory supplied edits refuse.
    for flags,dependents in DCB_ROW_DEPENDENTS.items():
        if flags in draft and draft[flags]==0:
            for field in dependents:
                default=dcb_default(field)
                require(field not in draft or draft[field]==default,"CLEAR DCB ROW OPTIONS WHEN DISABLED")
                if field not in draft:g.pop(field,None)
    fields=dcb_summary(settings)["fields"]
    for flags,dependents in DCB_ROW_DEPENDENTS.items():
        if flags in draft or any(k in draft for k in dependents):
            require(fields[flags]&1 or all(fields[k]==dcb_default(k) for k in dependents),"DCB ROW OPTIONS REQUIRE ENABLE")
    pg="priority-group-flags"
    if fields[pg]&1 and (pg in draft or any(k in draft for k in DCB_ROW_DEPENDENTS[pg])):
        require(sum(fields["priority-group-bandwidth"])==100,"DCB GROUP BANDWIDTH MUST TOTAL 100")
        # NM's published priority-group semantics: each assigned normal
        # group's user priority shares total 100. ID15 is unrestricted.
        groups=fields["priority-group-id"];shares=fields["priority-bandwidth"]
        require(all(sum(shares[i] for i,gid in enumerate(groups) if gid==group)==100 for group in set(groups)-{15}),"EACH ASSIGNED DCB PRIORITY GROUP MUST TOTAL 100")
    # The caller verifies the entire resulting NM connection with installed
    # libnm before Update2. No NIC traffic control or active connection reapply.

def edit_ip_options(settings,key,draft):
    require(key in settings and isinstance(draft,dict) and bool(draft) and set(draft)<=set(IP_OPTION_FIELDS),"INVALID IP OPTIONS")
    for name,val in draft.items():
        field,signature,_=IP_OPTION_FIELDS[name]
        require(type(val) is bool if signature=="b" else exact_int(val,-1,4294967295),"INVALID IP OPTION")
        settings[key][field]=GLib.Variant(signature,val)


def summarize(settings, version, path, active, owner):
    c = settings.get("connection", {})
    kind=value(c,"type")
    require(kind in PROFILE_TYPES, "PROFILE TYPE NOT SUPPORTED")
    uid=value(c,"uuid")
    require(isinstance(uid,str) and UUID.fullmatch(uid),"INVALID PROFILE ID")
    wifi=settings.get("802-11-wireless",{})
    ssid=value(wifi,"ssid",[])
    ssid=label(bytes(ssid).decode("utf-8","replace"))
    key=value(settings.get("802-11-wireless-security",{}),"key-mgmt","none")
    return {"id":uid,"version":str(version),"path":path,"owner":owner,"name":label(value(c,"id","")),
            "type":PROFILE_TYPES[kind],"ssid":ssid,"security":label(key),
            "accessPoint":hotspot_link.is_ap(settings,value),"hidden":bool(value(wifi,"hidden",False)),"active":active,"passwordEditable":password_editable(settings),
            "autoconnect":bool(value(c,"autoconnect",True)),"priority":int(value(c,"autoconnect-priority",0)),
            "ipv4":ip_summary(settings.get("ipv4",{}),4),"ipv6":ip_summary(settings.get("ipv6",{}),6),
            "general":general_summary(settings),"link":link_summary(settings),"securityDetails":security_summary(settings),
            "proxy":proxy_summary(settings),"dcb":dcb_summary(settings),"ipv4Options":ip_options(settings,"ipv4"),"ipv6Options":ip_options(settings,"ipv6"),"dsl":dsl_link.summary(settings),"ppp":dsl_link.ppp_summary(settings),"macsec":macsec_link.summary(settings),"mobile":mobile_link.summary(settings)}

def edit_ip(settings, name, draft, family):
    base={"method","addresses","gateway","dns","ignoreAutoDns"}
    optional={"dnsSearch","dhcpId","routes"} | ({"privacy","addrGenMode"} if family==6 else set())
    require(isinstance(draft,dict) and base<=set(draft)<=base|optional, "INVALID IP DRAFT")
    require(name in settings and ip_summary(settings[name],family)["editable"], "ADVANCED IP SETTINGS REQUIRE ADVANCED EDITOR")
    group=settings[name]
    method=draft["method"]
    require(method in ip_methods(family), "INVALID IP METHOD")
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
    require(method not in {"disabled","link-local","ignore"} or (not ips and not dns and gateway is None and not draft["ignoreAutoDns"]), "CLEAR IP VALUES WHEN DISABLED/LINK-LOCAL")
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
    if "dnsSearch" in draft:
        search=draft["dnsSearch"]
        require(isinstance(search,list) and len(search)<=16 and all(type(x) is str and 0<len(x)<=253 and not any(c.isspace() or unicodedata.category(c) in {"Cc","Cf"} for c in x) for x in search),"INVALID DNS SEARCH DOMAINS")
        group["dns-search"]=GLib.Variant("as",search)
    if "dhcpId" in draft:
        identifier=draft["dhcpId"]
        require(type(identifier) is str and len(identifier)<=256 and label(identifier)==identifier,"INVALID DHCP IDENTIFIER")
        key="dhcp-client-id" if family==4 else "dhcp-duid"
        if identifier:group[key]=GLib.Variant("s",identifier)
        else:group.pop(key,None)
    if "routes" in draft:
        require(ip_route_summary(group,family)[1],"ADVANCED ROUTE ATTRIBUTES PRESERVED // READ ONLY")
        routes=draft["routes"]
        require(isinstance(routes,list) and len(routes)<=16,"TOO MANY ROUTES")
        records=[]
        for row in routes:
            require(isinstance(row,dict) and set(row)=={"dest","prefix","nextHop","metric"} and all(type(v) is str and len(v)<=128 for v in row.values()),"INVALID ROUTE")
            try:
                network=ipaddress.ip_network(row["dest"]+"/"+row["prefix"],strict=False)
                hop=ipaddress.ip_address(row["nextHop"]) if row["nextHop"] else None
                metric=int(row["metric"]) if row["metric"] else -1
            except (ValueError,TypeError):raise Refused("INVALID ROUTE DESTINATION, PREFIX, GATEWAY OR METRIC")
            require(network.version==family and (hop is None or hop.version==family) and -1<=metric<=4294967295,"INVALID ROUTE FAMILY OR METRIC")
            rec={"dest":GLib.Variant("s",str(network.network_address)),"prefix":GLib.Variant("u",network.prefixlen)}
            if hop:rec["next-hop"]=GLib.Variant("s",str(hop))
            if metric>=0:rec["metric"]=GLib.Variant("u",metric)
            records.append(rec)
        group.pop("routes",None)
        group["route-data"]=GLib.Variant("aa{sv}",records)
    if family==6:
        for field,key,choices in (("privacy","ip6-privacy",{-1,0,1,2}),("addrGenMode","addr-gen-mode",{0,1,2,3})):
            if field in draft:
                require(type(draft[field]) is int and draft[field] in choices,"INVALID IPV6 MODE")
                group[key]=GLib.Variant("i",draft[field])


def compile_edit(settings,draft,vpn_ids=(),zones=(),wifi_devices=(),wired_devices=(),infiniband_devices=(),virtual_parents=(),mobile_devices=()):
    require(isinstance(draft,dict) and set(draft)<={"name","autoconnect","priority","ipv4","ipv6","general","link","proxy","dcb","ipv4Options","ipv6Options","dsl","ppp","macsec","mobile"} and bool(draft),"INVALID PROFILE DRAFT")
    c=settings["connection"]
    if "name" in draft:
        name=draft["name"]
        require(type(name) is str and name.strip() and len(name)<=128 and label(name)==name,"INVALID PROFILE NAME")
        c["id"]=GLib.Variant("s",name)
    if "autoconnect" in draft:
        require(type(draft["autoconnect"]) is bool,"INVALID AUTOCONNECT")
        c["autoconnect"]=GLib.Variant("b",draft["autoconnect"])
    if "priority" in draft:
        require(type(draft["priority"]) is int and -999<=draft["priority"]<=999,"PRIORITY MUST BE -999 THROUGH 999")
        c["autoconnect-priority"]=GLib.Variant("i",draft["priority"])
    for family in (4,6):
        key="ipv"+str(family)
        if key in draft: edit_ip(settings,key,draft[key],family)
    if "general" in draft:edit_general(settings,draft["general"],vpn_ids,zones)
    if "link" in draft:edit_link(settings,draft["link"],wifi_devices=wifi_devices,wired_devices=wired_devices,infiniband_devices=infiniband_devices,virtual_parents=virtual_parents)
    elif value(c,"type")=="wireguard":
        try: wg_link.omit_secrets(settings)
        except wg_link.WireGuardRefused as exc:raise Refused(str(exc))
    if "proxy" in draft:edit_proxy(settings,draft["proxy"])
    if "dcb" in draft:edit_dcb(settings,draft["dcb"])
    try:
        if "dsl" in draft:dsl_link.edit(settings,draft["dsl"],wired_devices)
        if "ppp" in draft:dsl_link.edit_ppp(settings,draft["ppp"])
    except dsl_link.DslRefused as exc:raise Refused(str(exc))
    if "macsec" in draft:
        try:
            def validate_parent(config,edit):
                import virtual_link_profile
                try:virtual_link_profile.validate_parent(config,edit,virtual_parents,{"802-3-ethernet","vlan","bond","bridge","team"},False)
                except virtual_link_profile.VirtualLinkRefused as exc:raise macsec_link.MacsecRefused(str(exc))
            macsec_link.stage_edit(settings,draft["macsec"],validate_parent)
        except macsec_link.MacsecRefused as exc:raise Refused(str(exc))
    if "mobile" in draft:
        try:mobile_link.edit(settings,draft["mobile"],mobile_devices)
        except mobile_link.MobileRefused as e:raise Refused(str(e))
    for family in (4,6):
        key="ipv"+str(family)
        if key+"Options" in draft:edit_ip_options(settings,key,draft[key+"Options"])
    variant=encode(settings)
    try:
        connection=NM.SimpleConnection.new_from_dbus(variant)
        require(connection.verify(),"NETWORKMANAGER VALIDATION REFUSED")
        if "password" in draft.get("dsl",{}):require(connection.verify_secrets(),"NETWORKMANAGER REJECTED PPPoE SECRET")
        if "cak" in draft.get("macsec",{}):require(connection.verify_secrets(),"NETWORKMANAGER REJECTED MACSEC CAK")
        if set(draft.get("mobile",{}))&{"password","pin"}:require(connection.verify_secrets(),"NETWORKMANAGER REJECTED MOBILE SECRET")
        if value(c,"type")=="wireguard" and wg_link.has_replacement(draft.get("link",{})):require(connection.verify_secrets(),"NETWORKMANAGER REJECTED WIREGUARD SECRET")
    except GLib.Error:
        raise Refused("NETWORKMANAGER VALIDATION REFUSED")
    return variant

def valid_password(security,password):
    require(type(password) is str,"INVALID WI-FI PASSWORD")
    if security=="wpa-psk":
        require((8<=len(password)<=63 and all(32<=ord(c)<=126 for c in password)) or bool(re.fullmatch(r"[0-9a-fA-F]{64}",password)),"WPA2 PASSWORD MUST BE 8–63 ASCII CHARACTERS OR 64 HEX")
    elif security=="sae":
        require(1<=len(password.encode("utf-8"))<=256 and not any(unicodedata.category(c) in {"Cc"} for c in password),"INVALID WPA3 PASSWORD")
    else:
        require(password=="","PASSWORD NOT USED FOR THIS SECURITY")

def compile_password(settings,password):
    require(password_editable(settings),"PERSONAL SYSTEM-SAVED PASSWORD ONLY // USE ADVANCED EDITOR")
    sec=settings["802-11-wireless-security"]
    valid_password(value(sec,"key-mgmt"),password)
    sec["psk"]=GLib.Variant("s",password)
    variant=encode(settings)
    try:
        connection=NM.SimpleConnection.new_from_dbus(variant)
        require(connection.verify() and connection.verify_secrets(),"NETWORKMANAGER REJECTED CREDENTIAL UPDATE")
    except GLib.Error:
        raise Refused("NETWORKMANAGER REJECTED CREDENTIAL UPDATE")
    return variant

def new_wifi_groups(ssid,hidden,autoconnect):
    require(type(ssid) is str and 1<=len(ssid.encode("utf-8"))<=32 and not any(unicodedata.category(c) in {"Cc","Cf"} for c in ssid),"SSID MUST BE 1–32 UTF-8 BYTES")
    identifier=str(uuid.uuid4())
    return identifier,{"connection":{"id":GLib.Variant("s",ssid),"uuid":GLib.Variant("s",identifier),"type":GLib.Variant("s","802-11-wireless"),"autoconnect":GLib.Variant("b",autoconnect)},
        "802-11-wireless":{"ssid":GLib.Variant("ay",ssid.encode("utf-8")),"mode":GLib.Variant("s","infrastructure"),"hidden":GLib.Variant("b",hidden)},
        "ipv4":{"method":GLib.Variant("s","auto")},"ipv6":{"method":GLib.Variant("s","auto")}}

def enterprise_template(owner):
    _,data=new_wifi_groups("New enterprise Wi-Fi",False,False)
    return summarize(data,0,"",False,owner)

def new_enterprise_profile(ssid,hidden,autoconnect,draft):
    require(isinstance(draft,dict) and draft.get("enabled") is True,"ENTER EAP SETTINGS")
    identifier,data=new_wifi_groups(ssid,hidden,autoconnect)
    return identifier,compile_enterprise(data,draft)

def hidden_profile(request):
    security=request["security"];password=request["password"]
    if security=="wpa-eap":
        require(password=="" and "enterprise" in request,"ENTER EAP SETTINGS")
        return new_enterprise_profile(request["ssid"],True,False,request["enterprise"])
    require("enterprise" not in request and security in {"open","wpa-psk","sae","owe"} and type(password) is str,"UNSUPPORTED HIDDEN SECURITY")
    valid_password(security,password)
    identifier,groups=new_wifi_groups(request["ssid"],True,request["connect"])
    if security!="open":
        groups["802-11-wireless-security"]={"key-mgmt":GLib.Variant("s",security)}
        if security in {"wpa-psk","sae"}:groups["802-11-wireless-security"]["psk"]=GLib.Variant("s",password)
    variant=encode(groups)
    try:
        connection=NM.SimpleConnection.new_from_dbus(variant)
        require(connection.verify() and connection.verify_secrets(),"NETWORKMANAGER REJECTED HIDDEN PROFILE")
    except GLib.Error:raise Refused("NETWORKMANAGER REJECTED HIDDEN PROFILE")
    return identifier,variant

def enterprise_onboarding(request,backend,paths,active):
    prepare=request["action"]=="prepare-enterprise"
    keys={"action","ssid","deviceName","security"}
    require(set(request)==(keys if prepare else keys|{"owner","device","ap","bssid","enterprise"}),"INVALID ENTERPRISE CONNECT REQUEST")
    ssid=request["ssid"];name=request["deviceName"];security=request["security"]
    require(security in {"wpa-eap","wpa2-eap"} and type(ssid) is str and ssid_text(ssid.encode("utf-8"))==ssid and wifi_interface(name),"UNSUPPORTED OR NONEXACT ENTERPRISE OBSERVATION")
    devices=[d for d in backend.devices() if d["name"]==name and d["ready"]]
    require(len(devices)==1,"OBSERVED WI-FI ADAPTER NO LONGER READY // CHOOSE AGAIN")
    device=devices[0]["path"]
    # Never create over an existing compatible saved or quarantined profile;
    # the existing profile admission/Trash owner must handle those.
    for path in paths:
        data,_=backend.read(path,active)
        if bytes(value(data.get("802-11-wireless",{}),"ssid",[]))==ssid.encode("utf-8") and wifi_connect_security(data,"enterprise"):
            raise Refused("MATCHING ENTERPRISE PROFILE EXISTS // CHOOSE SAVED PROFILE")
    aps=backend.enterprise_access_points(device,ssid,security)
    require(bool(aps),"NO EXACT COMPATIBLE ENTERPRISE ACCESS POINT // SCAN AGAIN")
    if prepare:return {"ok":True,"owner":backend.owner,"device":device,"accessPoints":aps,"template":enterprise_template(backend.owner),"notice":"ENTER EAP SECURITY // NOT CONNECTING"}
    require(request["owner"]==backend.owner and request["device"]==device,"NETWORK OWNER OR ADAPTER CHANGED // CHOOSE AGAIN")
    match=[ap for ap in aps if ap["path"]==request["ap"] and ap["bssid"]==request["bssid"]]
    require(len(match)==1,"ENTERPRISE ACCESS POINT CHANGED // CHOOSE AGAIN")
    identifier,settings=new_enterprise_profile(ssid,False,False,request["enterprise"])
    path,activation=backend.add_activate(settings,device,match[0]["path"])
    notice=backend.connection_state(activation)
    current_active=backend.active_paths();data,version=backend.read(path,current_active)
    row=summarize(data,version,path,path in current_active,backend.owner)
    require(row["id"]==identifier and row["ssid"]==ssid and row["security"]=="wpa-eap","NEW PROFILE READBACK UNKNOWN // REFRESH")
    return {"ok":True,"profile":row,"notice":notice}

def check_device(backend,request):
    devices=backend.devices()
    require(request["owner"]==backend.owner and any(row["path"]==request["device"] and row["ready"] for row in devices),"WI-FI ADAPTER CHANGED, DISABLED OR UNAVAILABLE // REFRESH")
    return request["device"]


class Native:
    def __init__(self):
        self.bus=Gio.bus_get_sync(Gio.BusType.SYSTEM,None)
        self.trash_store=quarantine.Store()
        self.bus_id=self.bus.call_sync("org.freedesktop.DBus","/org/freedesktop/DBus","org.freedesktop.DBus","GetId",
            None,GLib.VariantType.new("(s)"),Gio.DBusCallFlags.NO_AUTO_START,2000,None).unpack()[0]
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
    def interface_names(self):
        paths=self.call(ROOT,NM_NAME,"GetDevices",None,"(ao)").unpack()[0]
        require(len(paths)<=64,"DEVICE INVENTORY LIMIT EXCEEDED")
        return {self.prop(path,NM_NAME+".Device","Interface") for path in paths}
    def devices(self):
        radio=self.prop(ROOT,NM_NAME,"WirelessEnabled") and self.prop(ROOT,NM_NAME,"WirelessHardwareEnabled")
        paths=self.call(ROOT,NM_NAME,"GetDevices",None,"(ao)").unpack()[0]
        require(len(paths)<=64,"DEVICE INVENTORY LIMIT EXCEEDED")
        rows=[]
        for path in paths:
            iface=NM_NAME+".Device"
            if self.prop(path,iface,"DeviceType")!=2:continue
            managed=bool(self.prop(path,iface,"Managed"))
            try:permanent=self.prop(path,iface+".Wireless","PermHwAddress")
            except GLib.Error:permanent=""
            try: caps=int(self.prop(path,iface+".Wireless","WirelessCapabilities"))
            except GLib.Error:caps=0
            required=int(NM.DeviceWifiCapabilities.AP|NM.DeviceWifiCapabilities.RSN|NM.DeviceWifiCapabilities.CIPHER_CCMP)
            rows.append({"path":path,"name":label(self.prop(path,iface,"Interface")),
                         "hotspotCapable":caps&required==required,
                         "managed":managed,"permanentMac":permanent.upper() if wifi_mac(permanent) else "",
                         "ready":bool(radio and managed),
                         "active":self.prop(path,iface,"ActiveConnection")!="/"})
        return rows
    def extra_devices(self,kind,matching_paths):
        paths=self.call(ROOT,NM_NAME,"GetDevices",None,"(ao)").unpack()[0]
        require(len(paths)<=64,"DEVICE INVENTORY LIMIT EXCEEDED")
        rows=[]
        for path in paths:
            iface=NM_NAME+".Device"
            native=self.prop(path,iface,"DeviceType")
            if native!=EXTRA_DEVICE_TYPES[kind]:
                # Generic PPP can belong to mobile or another protocol.
                # Only classify it as DSL when its observed active profile is
                # explicitly an ADSL/PPPoE connection from this inventory.
                if kind!="dsl" or native!=int(NM.DeviceType.PPP):continue
                ac=self.prop(path,iface,"ActiveConnection")
                if ac=="/" or self.prop(ac,NM_NAME+".Connection.Active","Connection") not in matching_paths:continue
            name=label(self.prop(path,iface,"Interface"))
            rows.append({"path":path,"name":name,"managed":bool(self.prop(path,iface,"Managed")),
                         "activated":self.prop(path,iface,"State")==int(NM.DeviceState.ACTIVATED)})
        return sorted(rows,key=lambda row:(row["name"].casefold(),row["path"]))
    def mobile_devices(self):
        paths=self.call(ROOT,NM_NAME,"GetDevices",None,"(ao)").unpack()[0]
        require(len(paths)<=64,"DEVICE INVENTORY LIMIT EXCEEDED")
        rows=[]
        for path in paths:
            iface=NM_NAME+".Device"
            if self.prop(path,iface,"DeviceType")!=int(NM.DeviceType.MODEM):continue
            try:
                modem=iface+".Modem";ident=self.prop(path,modem,"DeviceId")
                caps=self.prop(path,modem,"CurrentCapabilities")
                if not caps:caps=self.prop(path,modem,"ModemCapabilities")
                name=label(self.prop(path,iface,"Interface"))
            except GLib.Error:continue
            if not mobile_link.text_ok(ident,256) or not ident:continue
            rows.append({"path":path,"name":name,"deviceId":ident,"ready":bool(self.prop(path,iface,"Managed")),"gsm":bool(caps&(4|8|64)),"cdma":bool(caps&2)})
        return rows
    def virtual_parent_devices(self):
        paths=self.call(ROOT,NM_NAME,"GetDevices",None,"(ao)").unpack()[0]
        require(len(paths)<=64,"DEVICE INVENTORY LIMIT EXCEEDED")
        native_types={int(NM.DeviceType.ETHERNET):"802-3-ethernet",int(NM.DeviceType.WIFI):"802-11-wireless",
                      int(NM.DeviceType.INFINIBAND):"infiniband",int(NM.DeviceType.BOND):"bond",int(NM.DeviceType.BRIDGE):"bridge",
                      int(NM.DeviceType.TEAM):"team",int(NM.DeviceType.VLAN):"vlan",int(NM.DeviceType.MACSEC):"macsec",
                      int(NM.DeviceType.IP_TUNNEL):"ip-tunnel",int(NM.DeviceType.WIREGUARD):"wireguard",int(NM.DeviceType.TUN):"tun",
                      int(NM.DeviceType.DUMMY):"dummy",int(NM.DeviceType.VETH):"veth",int(NM.DeviceType.PPP):"ppp",
                      int(NM.DeviceType.MODEM):"modem",int(NM.DeviceType.BT):"bluetooth",int(NM.DeviceType.LOOPBACK):"loopback"}
        rows=[]
        for path in paths:
            iface=NM_NAME+".Device";kind=native_types.get(self.prop(path,iface,"DeviceType"))
            if not kind or not self.prop(path,iface,"Managed"):continue
            name=self.prop(path,iface,"Interface")
            if not virtual_link.ifname(name):continue
            rows.append({"id":name,"label":name+" // "+kind,"kind":"device","path":path,"nativeType":kind,"version":""})
        return rows
    def ethernet_devices(self):
        paths=self.call(ROOT,NM_NAME,"GetDevices",None,"(ao)").unpack()[0]
        require(len(paths)<=64,"DEVICE INVENTORY LIMIT EXCEEDED")
        rows=[]
        for path in paths:
            iface=NM_NAME+".Device"
            if self.prop(path,iface,"DeviceType")!=1:continue
            name=self.prop(path,iface,"Interface")
            if type(name) is not str or name!=label(name):continue
            try:permanent=self.prop(path,NM_NAME+".Device.Wired","PermHwAddress")
            except GLib.Error:permanent=""
            rows.append({"path":path,"name":name,"ready":bool(self.prop(path,iface,"Managed")),
                         "active":self.prop(path,iface,"ActiveConnection")!="/",
                         "permanentMac":wired_link.canonical_mac(permanent,True) or ""})
        return rows
    def infiniband_devices(self):
        paths=self.call(ROOT,NM_NAME,"GetDevices",None,"(ao)").unpack()[0]
        require(len(paths)<=64,"DEVICE INVENTORY LIMIT EXCEEDED")
        rows=[]
        for path in paths:
            iface=NM_NAME+".Device"
            if self.prop(path,iface,"DeviceType")!=int(NM.DeviceType.INFINIBAND):continue
            name=self.prop(path,iface,"Interface")
            if not ib_link.valid_name(name):continue
            # NM Device.Infiniband exposes a 20-byte HwAddress (not an
            # Ethernet-style PermHwAddress). Stable identity is its last 8 bytes.
            try:address=self.prop(path,NM_NAME+".Device.Infiniband","HwAddress")
            except GLib.Error:address=self.prop(path,iface,"HwAddress")
            rows.append({"type":"infiniband","path":path,"name":name,"ready":bool(self.prop(path,iface,"Managed")),
                         "active":self.prop(path,iface,"ActiveConnection")!="/","permanentMac":ib_link.canonical_mac(address)})
        return rows
    def firewall_zones(self):
        # Explicit inventory only; never starts firewalld or changes zones.
        try:
            out=self.bus.call_sync("org.fedoraproject.FirewallD1","/org/fedoraproject/FirewallD1",
                "org.fedoraproject.FirewallD1.zone","getZones",None,GLib.VariantType.new("(as)"),
                Gio.DBusCallFlags.NO_AUTO_START,2000,None).unpack()[0]
            return sorted({z for z in out if type(z) is str and re.fullmatch(r"[A-Za-z0-9_-]{1,64}",z)})[:128]
        except GLib.Error:return []
    def add(self,settings):
        args=GLib.Variant.new_tuple(settings,GLib.Variant("u",33),GLib.Variant("a{sv}",{}))
        return self.call(ROOT+"/Settings",SETTINGS,"AddConnection2",args,"(oa{sv})",20000).unpack()[0]
    def transition_access_points(self,device,raw):
        # Quickshell reports a single security classification per network.
        # Only a current, same-device infrastructure AP advertising BOTH
        # RSN PSK and SAE proves a WPA2/WPA3 transition network.
        iface=NM_NAME+".Device.Wireless";ap_iface=NM_NAME+".AccessPoint"
        paths=self.call(device,iface,"GetAllAccessPoints",None,"(ao)").unpack()[0]
        require(len(paths)<=512,"ACCESS POINT INVENTORY LIMIT EXCEEDED // SCAN AGAIN")
        flags_type=getattr(NM,"80211ApSecurityFlags")
        required=int(flags_type.KEY_MGMT_PSK|flags_type.KEY_MGMT_SAE)
        rows=[]
        for path in paths:
            try:
                if bytes(self.prop(path,ap_iface,"Ssid"))!=raw or self.prop(path,ap_iface,"Mode")!=2:continue
                flags=self.prop(path,ap_iface,"RsnFlags")
                if flags&required!=required:continue
                bssid=self.prop(path,ap_iface,"HwAddress");frequency=self.prop(path,ap_iface,"Frequency")
                if wifi_mac(bssid) and type(frequency) is int:rows.append({"bssid":bssid.upper(),"frequency":frequency})
            except GLib.Error:continue
        return rows
    def enterprise_access_points(self,device,ssid,security):
        iface=NM_NAME+".Device.Wireless";ap_iface=NM_NAME+".AccessPoint"
        paths=self.call(device,iface,"GetAllAccessPoints",None,"(ao)").unpack()[0]
        require(len(paths)<=512,"ACCESS POINT INVENTORY LIMIT EXCEEDED // SCAN AGAIN")
        rows=[]
        for path in paths:
            try:
                raw=self.prop(path,ap_iface,"Ssid");bssid=self.prop(path,ap_iface,"HwAddress");mode=self.prop(path,ap_iface,"Mode")
                flags=self.prop(path,ap_iface,"RsnFlags" if security=="wpa2-eap" else "WpaFlags")
            except GLib.Error:continue
            if mode!=2 or bytes(raw)!=ssid.encode("utf-8") or not wifi_mac(bssid) or not flags&512 or flags&8192:continue
            rows.append({"path":path,"bssid":bssid.upper()})
        return sorted(rows,key=lambda r:(r["bssid"],r["path"]))
    def add_activate(self,settings,device,specific="/"):
        args=GLib.Variant.new_tuple(settings,GLib.Variant("o",device),GLib.Variant("o",specific),GLib.Variant("a{sv}",{"persist":GLib.Variant("s","disk")}))
        path,active,_=self.call(ROOT,NM_NAME,"AddAndActivateConnection2",args,"(ooa{sv})",20000).unpack()
        return path,active
    def activate(self,path,device):
        return self.call(ROOT,NM_NAME,"ActivateConnection",GLib.Variant("(ooo)",(path,device,"/")),"(o)",20000).unpack()[0]
    def connection_state(self,path):
        # Activation receipt is not connection success. Bound observation; do
        # not automatically retry, disconnect or alter another active profile.
        until=time.monotonic()+7
        while time.monotonic()<until:
            try: state=self.prop(path,NM_NAME+".Connection.Active","State")
            except GLib.Error:return "ACTIVATION ENDED // REFRESH"
            if state==2:return "CONNECTED // NETWORKMANAGER READBACK"
            if state in {3,4}:return "ACTIVATION FAILED OR DISCONNECTED // REFRESH"
            time.sleep(.2)
        return "ACTIVATION REQUESTED // CHECK CONNECTION STATUS"
    def hotspot_state(self,path):
        matches=[a for a in self.prop(ROOT,NM_NAME,"ActiveConnections") if self.prop(a,NM_NAME+".Connection.Active","Connection")==path]
        if len(matches)!=1:return "STATUS UNAVAILABLE"
        state=self.prop(matches[0],NM_NAME+".Connection.Active","State")
        return {1:"STARTING",2:"ACTIVE",3:"STOPPING",4:"STOPPED"}.get(state,"STATUS UNAVAILABLE")
    def active_paths(self):
        return {self.prop(path,NM_NAME+".Connection.Active","Connection") for path in self.prop(ROOT,NM_NAME,"ActiveConnections")}
    def disconnect(self,path):
        matches=[active for active in self.prop(ROOT,NM_NAME,"ActiveConnections") if self.prop(active,NM_NAME+".Connection.Active","Connection")==path]
        require(len(matches)==1,"PROFILE NOT UNIQUELY ACTIVE // USE OBSERVED ADAPTER")
        self.call(ROOT,NM_NAME,"DeactivateConnection",GLib.Variant("(o)",(matches[0],)),"()",20000)
        until=time.monotonic()+7
        while time.monotonic()<until:
            if path not in self.active_paths():
                return "PROFILE NO LONGER ACTIVE // NETWORKMANAGER READBACK"
            time.sleep(.2)
        return "DISCONNECT REQUESTED // PROFILE STILL ACTIVE; REFRESH"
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
    def update_enterprise(self,path,version,settings):
        # Persist + block auto-connect + no reapply. Never activate as a
        # side effect of an enterprise credential/security edit.
        args=GLib.Variant.new_tuple(settings,GLib.Variant("u",97),
                                    GLib.Variant("a{sv}",{"version-id":GLib.Variant("t",version)}))
        self.call(path,CONNECTION,"Update2",args,"(a{sv})",20000)
    def delete(self,path):
        self.call(path,CONNECTION,"Delete",None,"()",20000)

def marker(settings):
    return quarantine.parse_marker(value(settings.get("user",{}),"data",{}).get(quarantine.MARKER))

def set_marker(settings,content):
    user=settings.setdefault("user",{});data=dict(value(user,"data",{}))
    if content is None:data.pop(quarantine.MARKER,None)
    else:data[quarantine.MARKER]=content
    if data:user["data"]=GLib.Variant("a{ss}",data)
    else:user.pop("data",None)
    if not user:settings.pop("user",None)

def nonsecret(settings):
    return groups(NM.SimpleConnection.new_from_dbus(encode(settings)).to_dbus(NM.ConnectionSerializationFlags.WITH_NON_SECRET))

def digest(settings):
    clean=nonsecret(settings)
    # Full exact canonical nonsecret state, including user marker, excludes
    # no editable field. Hash only, never retain settings or values.
    raw=json.dumps([[g,[[k,v.get_type_string(),v.print_(True)] for k,v in sorted(values.items())]] for g,values in sorted(clean.items())],ensure_ascii=True,separators=(",",":"))
    return hashlib.sha256(raw.encode()).hexdigest()

def trash_rows(backend):
    store=getattr(backend,"trash_store",None)
    return store.load() if store else {}

def quarantine_state(settings,row,receipt,backend):
    m=marker(settings)
    if not m and not receipt:return ""
    if not m and receipt and receipt["phase"] in {"pending","restoring"} and not row["active"] and digest(settings)==receipt["originalDigest"]:
        same=receipt["owner"]==backend.owner and receipt["bus"]==getattr(backend,"bus_id","")
        if same and (receipt["phase"]=="restoring" or receipt["version"]==row["version"]):return "RESTORE PENDING // EXACT ORIGINAL"
    if not m or not receipt or m.get("invalid") or m.get("token")!=receipt["token"] or m.get("autoconnect")!=receipt["autoconnect"] or m.get("interface")!=receipt["interface"]:return "RECEIPT CONFLICT // REVIEW"
    if row["active"] or row["autoconnect"] or value(settings["connection"],"interface-name")!=receipt["quarantineInterface"] or digest(settings)!=receipt["digest"]:return "PROFILE CHANGED // REVIEW"
    if receipt["phase"]=="pending":return "TRASHED // PENDING RECEIPT VERIFIED"
    if receipt["phase"]!="trashed":return "OPERATION INCOMPLETE // REVIEW"
    same=receipt["owner"]==backend.owner and receipt["bus"]==getattr(backend,"bus_id","")
    if same and (receipt["version"]!=row["version"] or receipt["path"]!=row["path"]):return "PROFILE VERSION CHANGED // REVIEW"
    return "TRASHED" if same else "TRASHED // OWNER RESTARTED; EXACT MARKER VERIFIED"

def quarantine_action(request,backend,paths,active,for_connect=False):
    store=getattr(backend,"trash_store",None)
    require(store is not None,"NETWORK TRASH OWNER UNAVAILABLE")
    action="restore" if for_connect else request["action"];keys={"action","path","id","version","owner","confirmed"}
    require(set(request)==keys and request["confirmed"] is True,"CONFIRM EXACT PROFILE TRASH ACTION")
    with store.locked() as receipts:
        path=request["path"]
        require(request["owner"]==backend.owner and path in paths,"PROFILE OWNER CHANGED // REFRESH")
        settings,version=backend.read(path,active)
        row=summarize(settings,version,path,path in backend.active_paths(),backend.owner)
        require(row["id"]==request["id"] and row["version"]==request["version"],"PROFILE CHANGED // REFRESH")
        uid=row["id"];receipt=receipts.get(uid)
        require(not row["active"] and path not in backend.active_paths(),"DISCONNECT ACTIVE PROFILE BEFORE TRASH ACTION")
        if action=="trash":
            require(row["type"] not in {"bridge","bond","team"},"CONTROLLER TRASH REQUIRES ADVANCED RELATIONSHIP REVIEW")
            require(not marker(settings) and not receipt,"PROFILE ALREADY IN TRASH OR RECEIPT CONFLICT")
            token=quarantine.nonce();original=row["autoconnect"];original_interface=value(settings["connection"],"interface-name")
            require(quarantine.valid_interface(original_interface),"PROFILE INTERFACE NOT SUPPORTED")
            sentinel="pa-trash-"+token[:6]
            require(sentinel not in backend.interface_names(),"QUARANTINE INTERFACE COLLISION // RETRY")
            updated=nonsecret(settings);updated["connection"]["autoconnect"]=GLib.Variant("b",False)
            updated["connection"]["interface-name"]=GLib.Variant("s",sentinel)
            set_marker(updated,quarantine.marker_text(token,original,original_interface))
            require(NM.SimpleConnection.new_from_dbus(encode(updated)).verify(),"PROFILE QUARANTINE NOT SUPPORTED")
            expected=digest(updated)
            receipt={"id":uid,"path":path,"owner":backend.owner,"bus":backend.bus_id,"token":token,"autoconnect":original,"interface":original_interface,"quarantineInterface":sentinel,"digest":expected,"originalDigest":digest(settings),"version":str(version),"phase":"pending"}
            receipts[uid]=receipt;store.save(receipts)
            # No secrets retrieved or supplied. Exact CAS + block autoconnect;
            # marker and autoconnect=false commit in the same NM transaction.
            try:backend.update_enterprise(path,version,encode(updated))
            except Exception:
                # A definite unchanged readback can safely remove the pending
                # receipt. Otherwise retain fail-closed review state.
                try:
                    actual,ver=backend.read(path,backend.active_paths())
                    if ver==version and not marker(actual) and digest(actual)==digest(settings):
                        receipts.pop(uid);store.save(receipts)
                except Exception:pass
                raise
            actual,ver=backend.read(path,backend.active_paths())
            saved=summarize(actual,ver,path,path in backend.active_paths(),backend.owner)
            require(saved["id"]==uid and not saved["active"] and not saved["autoconnect"] and ver>version and digest(actual)==expected and marker(actual).get("token")==token,"TRASH RECEIPT INCOMPLETE // REVIEW; PROFILE NOT DELETED")
            receipt["version"]=str(ver);receipt["phase"]="trashed";store.save(receipts)
            return {"ok":True,"profile":dict(saved,trashState="TRASHED",trashCanRestore=True,trashCanBurn=True),"notice":"PROFILE MOVED TO TRASH // RECOVERABLE; SECRETS NOT READ"}
        # Explicit restore can reconcile a helper interruption after an
        # exact no-op pending write or after an exact completed restoration.
        if action=="restore" and not for_connect and receipt and not marker(settings) and digest(settings)==receipt["originalDigest"] and receipt["phase"] in {"pending","restoring"}:
            same=receipt["owner"]==backend.owner and receipt["bus"]==backend.bus_id
            require(same and (receipt["phase"]=="restoring" or receipt["version"]==str(version)),"INTERRUPTED RECEIPT OWNER CHANGED // REVIEW")
            receipts.pop(uid);store.save(receipts)
            return {"ok":True,"profile":row,"reconciled":True,"notice":"INTERRUPTED TRASH RECEIPT RECONCILED // EXACT ORIGINAL PROFILE"}
        state=quarantine_state(settings,row,receipt,backend)
        require(state.startswith("TRASHED"),state or "PROFILE NOT IN TRASH")
        if receipt["phase"]=="pending":
            receipt.update(phase="trashed",version=str(version),owner=backend.owner,bus=backend.bus_id,path=path);store.save(receipts)
        if action=="burn-trashed":
            # Exact reviewed fresh row + marker digest. NM Delete has no CAS;
            # check version again immediately before irreversible dispatch.
            receipt["phase"]="burning";store.save(receipts)
            actual,ver=backend.read(path,backend.active_paths())
            require(ver==version and digest(actual)==receipt["digest"] and path not in backend.active_paths(),"PROFILE CHANGED BEFORE BURN // REVIEW")
            try:
                backend.delete(path)
                require(path not in backend.paths(),"BURN RECEIPT UNCONFIRMED // REVIEW")
            except Exception:
                # Only a proved unchanged profile can return to Trash; no
                # automatic retry of the irreversible request.
                try:
                    actual,ver=backend.read(path,backend.active_paths())
                    if path in backend.paths() and ver==version and digest(actual)==receipt["digest"]:
                        receipt["phase"]="trashed";store.save(receipts)
                except Exception:pass
                raise
            receipts.pop(uid);store.save(receipts)
            return {"ok":True,"id":uid,"notice":"TRASHED PROFILE BURNED // NETWORKMANAGER READBACK"}
        updated=nonsecret(settings);updated["connection"]["autoconnect"]=GLib.Variant("b",receipt["autoconnect"]);set_marker(updated,None)
        if receipt["interface"] is None:updated["connection"].pop("interface-name",None)
        else:updated["connection"]["interface-name"]=GLib.Variant("s",receipt["interface"])
        expected=digest(updated)
        require(expected==receipt["originalDigest"],"ORIGINAL PROFILE DIGEST DIFFERS // REVIEW")
        receipt["phase"]="restoring";store.save(receipts)
        # A Connect-intent restoration must not itself trigger an automatic
        # connection. Keep the original autoconnect setting in the saved
        # profile, block its runtime autoconnect until an explicit activation.
        try:
            if for_connect:backend.update_enterprise(path,version,encode(updated))
            else:backend.update(path,version,encode(updated))
        except Exception:
            try:
                actual,ver=backend.read(path,backend.active_paths())
                if ver==version and digest(actual)==receipt["digest"]:
                    receipt["phase"]="trashed";store.save(receipts)
            except Exception:pass
            raise
        actual,ver=backend.read(path,backend.active_paths());saved=summarize(actual,ver,path,path in backend.active_paths(),backend.owner)
        require(saved["id"]==uid and ver>version and not marker(actual) and digest(actual)==expected and saved["autoconnect"]==receipt["autoconnect"],"RESTORE RECEIPT INCOMPLETE // REVIEW")
        receipts.pop(uid);store.save(receipts)
        return {"ok":True,"profile":saved,"notice":"PROFILE RESTORED // ORIGINAL AUTOCONNECT; SECRETS NOT READ"}

def wifi_connect_security(settings, observed):
    sec=settings.get("802-11-wireless-security",{})
    key=value(sec,"key-mgmt","none")
    if observed=="open":return not sec and "802-1x" not in settings
    if observed=="owe":return key=="owe"
    if observed=="personal":return key=="wpa-psk"
    if observed=="sae":return key=="sae"
    if observed=="enterprise":return key in {"wpa-eap","wpa-eap-suite-b-192","ieee8021x"}
    if observed=="legacy":return bool(sec) and key in {"none","ieee8021x"}
    return False

def wifi_transition_compatible(wifi,access_points):
    bound=mac_read(wifi,"bssid");band=value(wifi,"band","");channel=value(wifi,"channel",0)
    for ap in access_points:
        frequency=ap["frequency"]
        if bound and bound!=ap["bssid"]:continue
        if band=="bg" and not 2400<=frequency<2500:continue
        if band=="a" and not 4900<=frequency<5925:continue
        if band=="6GHz" and not 5925<=frequency<7125:continue
        if band not in {"","bg","a","6GHz",None}:continue
        if channel and NM.utils_wifi_freq_to_channel(frequency)!=channel:continue
        return True
    return False

def wifi_connect_plan(request,backend,paths,active,receipts):
    require(set(request)=={"action","ssid","deviceName","security","profileIds"},"INVALID WI-FI CONNECT INTENT")
    ssid=request["ssid"];name=request["deviceName"];security=request["security"];ids=request["profileIds"]
    try:raw=ssid.encode("utf-8") if type(ssid) is str else b""
    except UnicodeError:raw=b""
    require(ssid_text(raw)==ssid and bool(raw) and wifi_interface(name),"OBSERVED NETWORK IDENTITY NOT EXACT // USE SAVED PROFILE EDITOR")
    require(type(security) is str and security in {"open","owe","personal","sae","enterprise","legacy","unknown"} and isinstance(ids,list) and len(ids)<=64 and all(isinstance(x,str) and UUID.fullmatch(x) for x in ids),"INVALID WI-FI OBSERVATION")
    devices=[d for d in backend.devices() if d["name"]==name and d["ready"]]
    require(len(devices)==1,"OBSERVED WI-FI ADAPTER NO LONGER READY // CHOOSE AGAIN")
    device=devices[0];live=[];trashed=[];matching_trash=False;transition=None
    for path in paths:
        data,ver=backend.read(path,active)
        if value(data.get("connection",{}),"type")!="802-11-wireless":continue
        wifi=data.get("802-11-wireless",{})
        if hotspot_link.is_ap(data,value) or bytes(value(wifi,"ssid",[]))!=raw:continue
        row=summarize(data,ver,path,path in active,backend.owner)
        receipt=receipts.get(row["id"]);state=quarantine_state(data,row,receipt,backend)
        if state:matching_trash=True
        if not wifi_connect_security(data,security):
            if security!="sae" or not wifi_connect_security(data,"personal"):continue
            if transition is None:
                observe=getattr(backend,"transition_access_points",None)
                transition=observe(device["path"],raw) if observe else []
            if not wifi_transition_compatible(wifi,transition):continue
        # The trash sentinel is not the user's original device binding.
        interface=receipt["interface"] if state and receipt else value(data["connection"],"interface-name")
        if interface and interface!=name:continue
        mac=mac_read(wifi,"mac-address")
        if mac and mac!=device.get("permanentMac",""):continue
        if value(wifi,"mode","infrastructure") not in {None,"","infrastructure"}:continue
        exact={k:row[k] for k in ("id","version","owner","path","name","active","passwordEditable","security")}
        exact["trash"]=bool(state)
        if state:
            if state.startswith("TRASHED") and not row["active"]:trashed.append(exact)
        else:live.append(exact)
    # A same-SSID live profile always takes precedence over a quarantined one.
    # Exact native UUID evidence narrows live choices, not a guessed name.
    observed_live=[r for r in live if r["id"] in ids]
    choices=observed_live or live
    # A saved profile may lack usable credentials. If another link is
    # active, return the exact candidate so the UI can ask before switching.
    switch_secure=bool(device.get("active")) and security in {"personal","sae","enterprise","legacy"}
    if not matching_trash and len(live)<=1 and not (switch_secure and live):
        return {"ok":True,"route":"native","deviceActive":bool(device.get("active")),"savedKnown":bool(live),"notice":"WI-FI PROFILE ADMITTED"}
    if not choices:choices=trashed
    if not choices:
        return {"ok":False,"notice":"MATCHING PROFILE IN TRASH // NO EXACT COMPATIBLE RESTORE; REVIEW TRASH"}
    require(len(choices)<=64 and len({r["id"] for r in choices})==len(choices),"AMBIGUOUS PROFILE IDENTITY // REVIEW SAVED PROFILES")
    if len(choices)>1:return {"ok":True,"route":"choose","device":device["path"],"deviceActive":bool(device.get("active")),"candidates":choices,"notice":"CHOOSE EXACT SAVED WIFI PROFILE"}
    chosen=choices[0]
    if chosen["active"]:return {"ok":False,"notice":"EXACT PROFILE ALREADY ACTIVE // CHECK ADAPTER"}
    return {"ok":True,"route":"restore" if chosen["trash"] else "activate","device":device["path"],"deviceActive":bool(device.get("active")),"profile":chosen,
            "notice":"RESTORE EXACT TRASHED PROFILE FOR CONNECTION" if chosen["trash"] else "USE EXACT NON-TRASHED PROFILE"}

CONTROLLER_TYPES={"bridge","bond","team"}

def controller_snapshots(backend,paths,active):
    return [(path,*backend.read(path,active)) for path in paths]

def controller_profile(settings,version,path,backend,active,snapshots=None):
    row=summarize(settings,version,path,path in active,backend.owner)
    if row["type"] in CONTROLLER_TYPES:
        snapshots=snapshots if snapshots is not None else controller_snapshots(backend,backend.paths(),active)
        row["members"]=controller_link.members(settings,snapshots,active,backend.owner)
    return row

def controller_action(request,backend,paths,active,receipts):
    try:
        fields={"action","owner","path","id","version","operation","draft"}
        operation=request.get("operation")
        require(operation in {"add","edit","detach"} and set(request)==fields|({"member"} if operation!="add" else set()),"INVALID CONTROLLER MEMBER REQUEST")
        require(request["owner"]==backend.owner and request["path"] in paths and request["path"] not in active,"CONTROLLER CHANGED OR ACTIVE // REFRESH")
        snapshots=controller_snapshots(backend,paths,active)
        path=request["path"]
        parent,version=next((s,v) for p,s,v in snapshots if p==path)
        row=controller_profile(parent,version,path,backend,active,snapshots)
        require(row["type"] in CONTROLLER_TYPES and row["id"]==request["id"] and row["version"]==request["version"] and not quarantine_state(parent,row,receipts.get(row["id"]),backend),"CONTROLLER PROFILE CHANGED // REFRESH")
        require(sum(value(s.get("connection",{}),"uuid")==row["id"] for _,s,_ in snapshots)==1,"AMBIGUOUS CONTROLLER PROFILE // REFRESH")
        draft=request["draft"]
        if operation=="add":
            require(type(draft) is dict and set(draft)=={"devicePath","deviceName","deviceMac","name","mtu"},"INVALID PORT CREATION DRAFT")
            devices=[d for d in backend.ethernet_devices() if d.get("path")==draft["devicePath"] and d.get("name")==draft["deviceName"] and d.get("permanentMac")==draft["deviceMac"]]
            require(len(devices)==1,"DEVICE RECEIPT CHANGED // REFRESH")
            target=controller_link.add_port(parent,devices[0],draft["name"],draft["mtu"],snapshots)
            variant=encode(target)
            require(NM.SimpleConnection.new_from_dbus(variant).verify(),"NETWORKMANAGER PORT VALIDATION REFUSED")
            require(path not in backend.active_paths(),"CONTROLLER BECAME ACTIVE // REFRESH")
            member_path=backend.add(variant);member_version=0
        else:
            witness=request["member"]
            require(type(witness) is dict and set(witness)=={"owner","path","id","version"},"INVALID MEMBER RECEIPT")
            matches=[r for r in row["members"] if r["editable"] and all(r[k]==witness[k] for k in witness)]
            require(len(matches)==1,"EXACT INACTIVE PORT REQUIRED // REFRESH")
            member_path=witness["path"];target,member_version=next((s,v) for p,s,v in snapshots if p==member_path)
            old=summarize(target,member_version,member_path,False,backend.owner)
            require(not quarantine_state(target,old,receipts.get(old["id"]),backend),"PORT IN TRASH // RESTORE FIRST")
            if operation=="edit":controller_link.edit_port(target,draft)
            else:
                require(draft=={"confirmed":True},"CONFIRM DETACH EXACT SAVED PORT")
                controller_link.detach_port(target)
            variant=encode(target)
            require(NM.SimpleConnection.new_from_dbus(variant).verify(),"NETWORKMANAGER PORT VALIDATION REFUSED")
            require(not ({path,member_path}&backend.active_paths()),"CONTROLLER OR PORT BECAME ACTIVE // REFRESH")
            backend.update_enterprise(member_path,member_version,variant)
        current_active=backend.active_paths();current,new_version=backend.read(member_path,current_active)
        require(new_version>member_version and member_path not in current_active,"PORT READBACK UNKNOWN // REFRESH")
        # Compare canonical nonsecret entire settings so no unrelated link,
        # secret flags, or IP properties silently change.
        canonical=lambda s:groups(NM.SimpleConnection.new_from_dbus(encode(s)).to_dbus(NM.ConnectionSerializationFlags.WITH_NON_SECRET))
        require(canonical(current)==canonical(target),"PORT READBACK DIFFERS // REFRESH")
        after,parent_version=backend.read(path,current_active)
        require(parent_version==version and path not in current_active,"CONTROLLER CHANGED AFTER PORT SAVE // REFRESH")
        result=controller_profile(after,parent_version,path,backend,current_active)
        return {"ok":True,"profile":result,"member":controller_link.receipt(member_path,current,new_version,current_active,backend.owner),"notice":"PORT DETACHED // PROFILE RETAINED, AUTOCONNECT OFF" if operation=="detach" else "PORT SAVED // NOT ACTIVATED"}
    except controller_link.MemberRefused as e:raise Refused(str(e))
    except GLib.Error:raise Refused("NETWORKMANAGER PORT ACTION OR VALIDATION REFUSED // REFRESH")

def create_saved_profile(request,backend,paths,active):
    kind=request.get("type")
    prepare=request["action"]=="prepare-create"
    try:
        require(type(kind) is str and kind in create_link.BUILDERS,"PROFILE CREATION NOT AVAILABLE FOR THIS TYPE")
        require(set(request)==({"action","type"} if prepare else {"action","type","owner","draft"}),"INVALID NEW PROFILE REQUEST")
        if not prepare:require(request["owner"]==backend.owner,"PROFILE OWNER CHANGED // REFRESH")
        snapshots=controller_snapshots(backend,paths,active)
        rows=[settings for _,settings,_ in snapshots]
        interfaces=getattr(backend,"interface_names",lambda:[])() if create_link.BUILDERS[kind][2] else []
        wired=getattr(backend,"ethernet_devices",lambda:[])() if kind in CONTROLLER_TYPES or kind=="dsl" else []
        ib=getattr(backend,"infiniband_devices",lambda:[])() if kind=="infiniband" else []
        mobile=getattr(backend,"mobile_devices",lambda:[])() if kind=="mobile" else []
        providers=mobile_link.provider_catalog() if kind=="mobile" and prepare else []
        parents=virtual_parent_choices(backend,paths,active) if kind in {"ip-tunnel","vlan","macsec"} else []
        vpn=unique_vpn_candidates([entry for data in rows if (entry:=vpn_candidate(data))])
        zones=getattr(backend,"firewall_zones",lambda:[])()
        if prepare:
            settings=create_link.prepare(kind,rows,interfaces)
            row=summarize(settings,0,"",False,backend.owner)
            for key in ("id","path","version"):row.pop(key,None)
            if kind in CONTROLLER_TYPES:row["members"]=[]
            row["newDraft"]=True
            return {"ok":True,"type":kind,"owner":backend.owner,"template":row,"devices":ib or wired or mobile,"parentChoices":parents,"mobileProviders":providers,"vpnProfiles":vpn,"firewallZones":zones,"notice":"NEW PROFILE DRAFT // NOT SAVED OR CONNECTED"}
        settings,draft=create_link.from_draft(kind,request["draft"],rows,interfaces)
        enterprise=draft.pop("enterprise",None)
        if enterprise is not None:
            require(kind=="macsec" and isinstance(enterprise,dict) and enterprise.get("enabled") is True,"802.1X CREATION NOT APPLICABLE")
            macsec=draft.pop("macsec",{})
            require(not ({"cak","ckn","mode"}&set(macsec)),"DO NOT MIX PSK AND EAP")
            try:
                def validate_parent(config,edit):
                    virtual_link.validate_parent(config,edit,parents,{"802-3-ethernet","vlan","bond","bridge","team"},False)
                macsec_link.stage_edit(settings,macsec,validate_parent)
            except (macsec_link.MacsecRefused,virtual_link.VirtualLinkRefused) as exc:raise Refused(str(exc))
            compile_enterprise(settings,enterprise)
        variant=compile_edit(settings,draft,[r["id"] for r in vpn],zones,wired_devices=wired,infiniband_devices=ib,virtual_parents=parents,mobile_devices=mobile)
        identifier=value(settings["connection"],"uuid")
        candidate=NM.SimpleConnection.new_from_dbus(variant)
        require(candidate.normalize()[0],"NETWORKMANAGER NEW PROFILE NORMALIZATION REFUSED")
        expected=candidate.to_dbus(NM.ConnectionSerializationFlags.WITH_NON_SECRET)
    except (Refused,create_link.CreationRefused,GLib.Error) as exc:
        return {"ok":False,"notWritten":True,"notice":str(exc) if not isinstance(exc,GLib.Error) else "NETWORKMANAGER VALIDATION REFUSED"}
    path=backend.add(variant)
    active=backend.active_paths()
    current,version=backend.read(path,active)
    row=summarize(current,version,path,path in active,backend.owner)
    require(row["id"]==identifier and row["type"]==kind and not row["active"] and not row["autoconnect"] and version>0,"NEW PROFILE READBACK UNKNOWN // REFRESH")
    actual_connection=NM.SimpleConnection.new_from_dbus(encode(current))
    require(actual_connection.normalize()[0],"NEW PROFILE READBACK UNKNOWN // REFRESH")
    actual=actual_connection.to_dbus(NM.ConnectionSerializationFlags.WITH_NON_SECRET)
    require(groups(actual)==groups(expected),"NEW PROFILE READBACK DIFFERS // REFRESH")
    if kind in CONTROLLER_TYPES:row=controller_profile(current,version,path,backend,active)
    return {"ok":True,"profile":row,"notice":"PROFILE SAVED // INACTIVE"}

def hotspot_action(request,backend,paths,active,receipts):
    action=request["action"]
    devices=backend.devices()
    # Device receipt deliberately omits configuration and secrets.
    def project(data,version,path,active):
        row=summarize(data,version,path,path in active,backend.owner)
        adapters=[d for d in devices if d.get("hotspotCapable") and hotspot_link.startable(data,d,value,mac_read)]
        return {**{k:row[k] for k in ("id","version","owner","path","name","ssid","active","security")},
                "adapters":[d["path"] for d in adapters],"state":backend.hotspot_state(path) if path in active else "INACTIVE"}
    if action=="hotspot-list":
        require(set(request)=={"action"},"INVALID HOTSPOT INVENTORY")
        rows=[]
        for path in paths:
            data,version=backend.read(path,active)
            if not hotspot_link.is_ap(data,value):continue
            row=summarize(data,version,path,path in active,backend.owner)
            if not quarantine_state(data,row,receipts.get(row["id"]),backend):rows.append(project(data,version,path,active))
        return {"ok":True,"owner":backend.owner,"devices":devices,"profiles":rows,"notice":"HOTSPOT INVENTORY // NO CONNECTION CHANGES"}
    require(request.get("owner")==backend.owner,"HOTSPOT OWNER CHANGED // REFRESH")
    if action=="hotspot-create":
        require(set(request)=={"action","owner","adapter","ssid","security","password"},"INVALID HOTSPOT DRAFT")
        device=hotspot_link.admit_adapter(request["adapter"],devices,require)
        data=hotspot_link.build(request,device,require,ssid_text,valid_password)
        variant=encode(data)
        candidate=NM.SimpleConnection.new_from_dbus(variant)
        require(candidate.normalize()[0] and candidate.verify() and candidate.verify_secrets(),"NETWORKMANAGER REJECTED SECURE HOTSPOT")
        expected=groups(candidate.to_dbus(NM.ConnectionSerializationFlags.WITH_NON_SECRET))
        path=backend.add(variant)
        active=backend.active_paths();current,version=backend.read(path,active)
        actual=NM.SimpleConnection.new_from_dbus(encode(current))
        require(actual.normalize()[0] and groups(actual.to_dbus(NM.ConnectionSerializationFlags.WITH_NON_SECRET))==expected and path not in active and version>0,"HOTSPOT SAVE READBACK UNKNOWN // REFRESH")
        return {"ok":True,"profile":project(current,version,path,active),"devices":backend.devices(),"notice":"HOTSPOT SAVED // INACTIVE; START SEPARATELY"}
    keys={"action","owner","path","id","version"}
    require(set(request)==keys|({"adapter"} if action=="hotspot-start" else {"confirmed"}),"INVALID HOTSPOT ACTION")
    path=request["path"]
    require(path in paths,"HOTSPOT PROFILE NOT OBSERVED // REFRESH")
    data,version=backend.read(path,active)
    row=summarize(data,version,path,path in active,backend.owner)
    require(hotspot_link.is_ap(data,value) and row["id"]==request["id"] and str(version)==request["version"] and not quarantine_state(data,row,receipts.get(row["id"]),backend),"HOTSPOT PROFILE CHANGED OR TRASHED // REFRESH")
    if action=="hotspot-start":
        require(path not in active,"HOTSPOT ALREADY ACTIVE OR STARTING")
        device=hotspot_link.admit_adapter(request["adapter"],devices,require,idle=True)
        require(hotspot_link.startable(data,device,value,mac_read),"SECURE HOTSPOT OR ADAPTER BINDING CHANGED // REVIEW")
        receipt=backend.activate(path,device["path"])
        backend.connection_state(receipt)
    else:
        require(request["confirmed"] is True and path in active,"CONFIRM EXACT ACTIVE HOTSPOT STOP")
        backend.disconnect(path)
    active=backend.active_paths();current,new_version=backend.read(path,active)
    require(value(current["connection"],"uuid")==row["id"] and hotspot_link.is_ap(current,value),"HOTSPOT ACTION READBACK UNKNOWN // REFRESH")
    result=project(current,new_version,path,active)
    return {"ok":True,"profile":result,"devices":backend.devices(),"notice":"HOTSPOT // "+result["state"]}

def execute(request, backend):
    require(isinstance(request,dict) and request.get("action") in {"list","edit","delete","create-hidden","activate","disconnect","password","password-for-connect","enterprise","wifi-security","read-proxy","trash","restore","burn-trashed","check-wifi","plan-wifi-connect","restore-for-connect","list-trash","read-type","controller-member","read-team-config","prepare-create","create-profile","hotspot-list","hotspot-create","hotspot-start","hotspot-stop","prepare-enterprise","connect-enterprise"},"INVALID REQUEST")
    action=request["action"]
    paths=backend.paths()
    active=backend.active_paths()
    if action in {"prepare-create","create-profile"}:return create_saved_profile(request,backend,paths,active)
    if action=="read-type":return extra_inventory(request,backend,paths,active)
    if action in {"prepare-enterprise","connect-enterprise"}:return enterprise_onboarding(request,backend,paths,active)
    if action in {"trash","restore","burn-trashed","restore-for-connect"}:return quarantine_action(request,backend,paths,active,for_connect=action=="restore-for-connect")
    receipts=trash_rows(backend)
    if action.startswith("hotspot-"):return hotspot_action(request,backend,paths,active,receipts)
    if action=="controller-member":return controller_action(request,backend,paths,active,receipts)
    if action=="plan-wifi-connect":return wifi_connect_plan(request,backend,paths,active,receipts)
    if action=="check-wifi":
        require(set(request)=={"action","ssid"} and type(request["ssid"]) is str and 0<len(request["ssid"])<=256,"INVALID WI-FI ADMISSION")
        for path in paths:
            data,ver=backend.read(path,active);c=data.get("connection",{})
            if value(c,"type")!="802-11-wireless":continue
            row=summarize(data,ver,path,path in active,backend.owner)
            if not row["accessPoint"] and row["ssid"]==label(request["ssid"]) and quarantine_state(data,row,receipts.get(row["id"]),backend):
                return {"ok":False,"notice":"MATCHING PROFILE IN TRASH // RESTORE OR CHOOSE EXACT NON-TRASHED SAVED PROFILE"}
        return {"ok":True,"notice":"WI-FI PROFILE ADMITTED"}
    if action in {"list","list-trash"}:
        require((action=="list-trash" and set(request)=={"action"}) or set(request)=={"action","type"} and request["type"] in set(PROFILE_TYPES.values()),"INVALID INVENTORY REQUEST")
        profiles=[];vpn_profiles=[];trashed=[];seen=set();snapshots=[]
        for path in paths:
            try:
                settings,version=backend.read(path,active)
                c=settings.get("connection",{})
                if request.get("type") in CONTROLLER_TYPES:snapshots.append((path,settings,version))
                if value(c,"type")=="vpn":
                    candidate=vpn_candidate(settings)
                    if candidate:vpn_profiles.append(candidate)
                    continue
                if value(c,"type") not in PROFILE_TYPES:continue
                row=summarize(settings,version,path,path in active,backend.owner)
                seen.add(row["id"])
                state=quarantine_state(settings,row,receipts.get(row["id"]),backend)
                if action=="list-trash" or row["type"]==request["type"]:
                    if state:trashed.append(dict(row,trashState=state,trashCanRestore=state.startswith(("TRASHED","RESTORE PENDING")),trashCanBurn=state.startswith("TRASHED")))
                    elif action=="list":profiles.append(row)
            except GLib.Error:
                raise Refused("PROFILE INVENTORY CHANGED OR UNAVAILABLE // REFRESH")
        if request.get("type") in CONTROLLER_TYPES:
            by_path={p:s for p,s,_ in snapshots}
            for row in profiles:row["members"]=controller_link.members(by_path[row["path"]],snapshots,active,backend.owner)
        profiles.sort(key=lambda row:(not row["active"],row["name"].casefold(),row["id"]))
        if action=="list-trash":
            # Global Trash needs only exact action identity and presentation,
            # not IP/security/enterprise metadata or unrelated VPN/firewall.
            keys=("id","path","owner","version","name","type","trashState","trashCanRestore","trashCanBurn")
            return {"ok":True,"trashedProfiles":[{k:r[k] for k in keys} for r in trashed],"trashMissingCount":len(set(receipts)-seen),"owner":backend.owner}
        return {"ok":True,"profiles":profiles,"trashedProfiles":trashed,"trashMissingCount":len(set(receipts)-seen),"owner":backend.owner,"devices":backend.devices() if action=="list" and request["type"]=="wifi" else getattr(backend,"ethernet_devices",lambda:[])() if action=="list" and request["type"] in {"ethernet","dsl",*CONTROLLER_TYPES} else getattr(backend,"infiniband_devices",lambda:[])() if action=="list" and request["type"]=="infiniband" else getattr(backend,"mobile_devices",lambda:[])() if action=="list" and request["type"]=="mobile" else [],
                "mobileProviders":mobile_link.provider_catalog() if action=="list" and request["type"]=="mobile" else [],
                "parentChoices":virtual_parent_choices(backend,paths,active) if action=="list" and request["type"] in {"ip-tunnel","vlan","macsec"} else [],
                "vpnProfiles":unique_vpn_candidates(vpn_profiles),
                "firewallZones":getattr(backend,"firewall_zones",lambda:[])(),
                "enterpriseTemplate":enterprise_template(backend.owner) if action=="list" and request["type"]=="wifi" else None}
    if action=="create-hidden":
        require(set(request)==({"action","owner","device","ssid","security","password","connect"}|({"enterprise"} if request.get("security")=="wpa-eap" else set())) and type(request["connect"]) is bool,"INVALID HIDDEN REQUEST")
        require(request["owner"]==backend.owner,"PROFILE OWNER CHANGED // REFRESH")
        device=check_device(backend,request) if request["connect"] else None
        identifier,settings=hidden_profile(request)
        # Avoid accidental second profile for an already saved hidden SSID.
        for existing in paths:
            data,_=backend.read(existing,active)
            wifi=data.get("802-11-wireless",{})
            if bytes(value(wifi,"ssid",[]))==request["ssid"].encode("utf-8") and (value(data.get("802-11-wireless-security",{}),"key-mgmt","open")==request["security"] or request["security"]=="wpa-eap" and wifi_connect_security(data,"enterprise")):
                raise Refused("MATCHING PROFILE EXISTS // SELECT SAVED PROFILE")
        if device:
            path,activation=backend.add_activate(settings,device)
            notice=backend.connection_state(activation)
        else:
            path=backend.add(settings)
            notice="HIDDEN PROFILE SAVED // NOT CONNECTED"
        data,version=backend.read(path,backend.active_paths())
        row=summarize(data,version,path,path in backend.active_paths(),backend.owner)
        require(row["id"]==identifier,"NEW PROFILE READBACK UNKNOWN // REFRESH")
        return {"ok":True,"profile":row,"notice":notice}
    keys={"action","path","id","version","owner"}
    require(set(request)==keys|({"draft"} if action in {"edit","enterprise","wifi-security"} else {"device"} if action=="activate" else {"password"} if action in {"password","password-for-connect"} else set() if action in {"read-proxy","read-team-config"} else {"confirmed"}),"INVALID PROFILE REQUEST")
    path=request["path"]
    require(request["owner"]==backend.owner and path in paths,"PROFILE OWNER CHANGED // REFRESH")
    settings,version=backend.read(path,active)
    row=summarize(settings,version,path,path in active,backend.owner)
    require(row["id"]==request["id"] and str(version)==request["version"],"PROFILE CHANGED // REFRESH")
    require(not quarantine_state(settings,row,receipts.get(row["id"]),backend),"PROFILE IN TRASH // RESTORE FIRST")
    if action=="read-team-config":
        require(row["type"]=="team" and row["link"]["rawAvailable"],"TEAM JSON SOURCE UNAVAILABLE")
        raw=team_link.config_source(settings)
        return {"ok":True,"teamConfig":{**{k:row[k] for k in ("id","path","owner","version")},"raw":raw},"notice":"LOCAL TEAM JSON LOADED"}
    if action=="read-proxy":
        return {"ok":True,"proxyDetails":proxy_details(settings,row),"notice":"PAC SOURCE LOADED LOCALLY"}
    if action=="wifi-security":
        variant=compile_wifi_security(settings,request["draft"])
        expected_settings=groups(NM.SimpleConnection.new_from_dbus(variant).to_dbus(NM.ConnectionSerializationFlags.WITH_NON_SECRET))
        expected=security_summary(expected_settings)
        backend.update_enterprise(path,version,variant)
        current,new_version=backend.read(path,backend.active_paths())
        saved=summarize(current,new_version,path,path in backend.active_paths(),backend.owner)
        actual_settings=groups(NM.SimpleConnection.new_from_dbus(encode(current)).to_dbus(NM.ConnectionSerializationFlags.WITH_NON_SECRET))
        require(saved["id"]==row["id"] and new_version>version and saved["securityDetails"]==expected,
                "WI-FI SECURITY READBACK DIFFERS // REFRESH")
        for group in (WIFI_SEC_GROUP,"802-1x"):
            require(actual_settings.get(group,{})==expected_settings.get(group,{}),"WI-FI SECURITY READBACK DIFFERS // REFRESH")
        return {"ok":True,"profile":saved,"notice":"WI-FI SECURITY SAVED // NEXT MANUAL CONNECTION; SECRET NOT READ BACK"}
    if action=="enterprise":
        draft=request["draft"]
        variant=compile_enterprise(settings,draft)
        # libnm drops default-valued properties on D-Bus serialization.
        # Canonicalize both sides without secrets for exact comparison.
        expected_settings=groups(NM.SimpleConnection.new_from_dbus(variant).to_dbus(NM.ConnectionSerializationFlags.WITH_NON_SECRET))
        expected=security_summary(expected_settings)
        expected_group=expected_settings.get("802-1x",{})
        backend.update_enterprise(path,version,variant)
        current,new_version=backend.read(path,backend.active_paths())
        saved=summarize(current,new_version,path,path in backend.active_paths(),backend.owner)
        require(saved["id"]==row["id"] and new_version>version and saved["securityDetails"]==expected,
                "ENTERPRISE PROFILE READBACK DIFFERS // REFRESH")
        # Exact non-secret path/identity/authentication readback without
        # printing sensitive values or requesting password verification.
        actual_settings=groups(NM.SimpleConnection.new_from_dbus(encode(current)).to_dbus(NM.ConnectionSerializationFlags.WITH_NON_SECRET))
        actual=actual_settings.get("802-1x",{})
        require(set(actual)==set(expected_group) and all(actual[key]==want for key,want in expected_group.items()),
                "ENTERPRISE PROFILE READBACK DIFFERS // REFRESH")
        if row["type"]=="macsec":require(actual_settings.get("macsec")==expected_settings.get("macsec"),"MACSEC EAP READBACK DIFFERS // REFRESH")
        return {"ok":True,"profile":saved,"notice":"ENTERPRISE PROFILE SAVED // NEXT MANUAL CONNECTION; STORED SECRETS NOT READ BACK"}
    if action in {"password","password-for-connect"}:
        if action=="password-for-connect":
            require(row["type"]=="wifi" and not row["active"] and not row["accessPoint"],"EXACT INACTIVE WI-FI PROFILE REQUIRED")
        variant=compile_password(settings,request["password"])
        expected=digest(settings)
        if action=="password-for-connect":backend.update_enterprise(path,version,variant)
        else:backend.update(path,version,variant)
        current,new_version=backend.read(path,backend.active_paths())
        saved=summarize(current,new_version,path,path in backend.active_paths(),backend.owner)
        require(saved["id"]==row["id"],"PASSWORD UPDATE RECEIPT UNKNOWN // REFRESH")
        if action=="password-for-connect":
            require(new_version>version and not saved["active"] and digest(current)==expected,
                    "EXACT INACTIVE PASSWORD UPDATE RECEIPT UNKNOWN // REFRESH")
        return {"ok":True,"profile":saved,"notice":"NETWORKMANAGER ACCEPTED NEW PASSWORD // NEXT CONNECTION; SECRET NOT READ BACK"}
    if action=="disconnect":
        require(row["type"]=="wifi" and row["active"] and request["confirmed"] is True,"CONFIRM ACTIVE WI-FI PROFILE DISCONNECT")
        notice=backend.disconnect(path)
        current,new_version=backend.read(path,backend.active_paths())
        saved=summarize(current,new_version,path,path in backend.active_paths(),backend.owner)
        require(saved["id"]==row["id"],"DISCONNECT READBACK UNKNOWN // REFRESH")
        return {"ok":True,"profile":saved,"notice":notice}
    if action=="activate":
        require(row["type"]=="wifi" and not row["accessPoint"],"USE HOTSPOT MODE FOR ACCESS POINT ACTIVATION")
        require(not row["active"],"PROFILE ALREADY ACTIVE")
        device=check_device(backend,request)
        activation=backend.activate(path,device)
        notice=backend.connection_state(activation)
        current,new_version=backend.read(path,backend.active_paths())
        saved=summarize(current,new_version,path,path in backend.active_paths(),backend.owner)
        require(saved["id"]==row["id"],"ACTIVATION READBACK UNKNOWN // REFRESH")
        return {"ok":True,"profile":saved,"notice":notice}
    if action=="delete":
        require(row["type"] not in CONTROLLER_TYPES,"CONTROLLER DELETE REQUIRES ADVANCED RELATIONSHIP REVIEW")
        require(request["confirmed"] is True,"CONFIRM EXACT PROFILE DELETE")
        require(path not in backend.active_paths(),"DISCONNECT ACTIVE PROFILE BEFORE DELETE")
        backend.delete(path)
        require(path not in backend.paths(),"DELETE RECEIPT UNCONFIRMED // REFRESH")
        return {"ok":True,"notice":"PROFILE DELETED","id":row["id"]}
    draft=request["draft"]
    general=draft.get("general",{}) if isinstance(draft,dict) else {}
    vpn_ids=[]
    if isinstance(general,dict) and "vpnId" in general:
        candidates=[]
        for other in paths:
            if other==path:continue
            observed,_=backend.read(other,active)
            candidate=vpn_candidate(observed)
            if candidate:candidates.append(candidate)
        vpn_ids=[r["id"] for r in unique_vpn_candidates(candidates)]
    zones=getattr(backend,"firewall_zones",lambda:[])() if isinstance(general,dict) and "zone" in general else []
    link=draft.get("link",{}) if isinstance(draft,dict) else {}
    wifi_devices=backend.devices() if row["type"]=="wifi" and isinstance(link,dict) and "interfaceName" in link and link["interfaceName"] else ()
    wired_edit=row["type"]=="ethernet" and "link" in draft
    wired_devices=getattr(backend,"ethernet_devices",lambda:[])() if (wired_edit and isinstance(link,dict) and "interfaceName" in link) or (row["type"]=="dsl" and isinstance(draft.get("dsl"),dict) and draft["dsl"].get("parent")) else []
    ib_edit=row["type"]=="infiniband" and "link" in draft
    ib_devices=getattr(backend,"infiniband_devices",lambda:[])() if ib_edit and isinstance(link,dict) and "interfaceName" in link and link["interfaceName"] else []
    if row["type"] in CONTROLLER_TYPES and isinstance(link,dict) and "interfaceName" in link:
        try: controller_link.controller_rename_guard(settings,link["interfaceName"],controller_snapshots(backend,paths,active))
        except controller_link.MemberRefused as e:raise Refused(str(e))
    virtual_edit=row["type"] in {"ip-tunnel","vlan"} and "link" in draft
    macsec_draft=draft.get("macsec",{})
    virtual_parents=virtual_parent_choices(backend,paths,active) if (virtual_edit and isinstance(link,dict) and link.get("parent")) or (isinstance(macsec_draft,dict) and "parent" in macsec_draft) else []
    mobile_devices=getattr(backend,"mobile_devices",lambda:[])() if row["type"]=="mobile" and isinstance(draft.get("mobile"),dict) and draft["mobile"].get("deviceId") else []
    variant=compile_edit(settings,draft,vpn_ids,zones,wifi_devices=wifi_devices,wired_devices=wired_devices,infiniband_devices=ib_devices,virtual_parents=virtual_parents,mobile_devices=mobile_devices)
    expected_mobile=mobile_link.summary(settings) if "mobile" in draft else None
    expected_virtual=virtual_link.summary(settings) if virtual_edit else None
    expected_team=team_link.summary(settings) if row["type"]=="team" and "link" in draft else None
    expected_team_config=team_link.config_source(settings) if expected_team is not None else None
    expected_bridge=bridge_link.summary(settings) if row["type"]=="bridge" and "link" in draft else None
    expected_macsec=groups(NM.SimpleConnection.new_from_dbus(variant).to_dbus(NM.ConnectionSerializationFlags.WITH_NON_SECRET)) if "macsec" in draft else None
    wg_edit=row["type"]=="wireguard" and "link" in draft
    expected_wg=wg_link.summary(settings) if wg_edit else None
    expected_ib=ib_link.summary(settings) if ib_edit else None
    expected_bond=bond_link.summary(settings) if row["type"]=="bond" and "link" in draft else None
    expected_wired= wired_link.summary(settings) if wired_edit else None
    expected_wake_password= wired_link.raw_wake_password(settings) if wired_edit else None
    expected_dcb=dcb_summary(settings) if "dcb" in draft else None
    expected_proxy=proxy_raw_projection(settings) if "proxy" in draft else None
    expected_ip={key:ip_summary(settings[key],family) for family in (4,6) if (key:="ipv"+str(family)) in draft}
    expected_dsl=dsl_link.summary(settings) if "dsl" in draft else None
    expected_ppp=dsl_link.ppp_summary(settings) if "ppp" in draft else None
    if (wg_edit and wg_link.has_replacement(draft["link"])) or row["type"] in {"macsec","team"} or (isinstance(draft.get("dsl"),dict) and "password" in draft["dsl"]) or (isinstance(draft.get("mobile"),dict) and set(draft["mobile"])&{"password","pin"}):
        # NM GetSettings deliberately excludes secrets. Persist requested
        # replacement, then verify exact nonsecret state and changed receipt.
        backend.update_enterprise(path,version,variant)
    else:backend.update(path,version,variant)
    current,new_version=backend.read(path,backend.active_paths())
    saved=summarize(current,new_version,path,path in backend.active_paths(),backend.owner)
    require(saved["id"]==row["id"] and new_version>version,"PROFILE READBACK UNKNOWN // REFRESH")
    if row["type"] in CONTROLLER_TYPES:saved=controller_profile(current,new_version,path,backend,backend.active_paths())
    for key,expected in request["draft"].items():
        if key in {"name","autoconnect","priority"}: require(saved[key]==expected,"PROFILE READBACK DIFFERS // REFRESH")
        elif key=="dcb":
            # Include implicitly reset dependent values and still-unmodified
            # known fields, not just the checkbox the operator clicked.
            require(saved["dcb"]==expected_dcb,"DCB READBACK DIFFERS // REFRESH")
        elif key=="proxy":
            require(proxy_raw_projection(current)==expected_proxy,"PROXY READBACK DIFFERS // REFRESH")
        elif key=="macsec":
            actual=groups(NM.SimpleConnection.new_from_dbus(encode(current)).to_dbus(NM.ConnectionSerializationFlags.WITH_NON_SECRET))
            require(actual.get("macsec")==expected_macsec.get("macsec") and actual.get("802-1x")==expected_macsec.get("802-1x") and value(actual["connection"],"interface-name")==value(expected_macsec["connection"],"interface-name"),"MACSEC READBACK DIFFERS // REFRESH")
        elif key=="dsl":
            require(saved["dsl"]==expected_dsl,"DSL READBACK DIFFERS // REFRESH")
        elif key=="ppp":
            require(saved["ppp"]==expected_ppp,"PPP READBACK DIFFERS // REFRESH")
        elif key=="mobile":
            require(saved["mobile"]==expected_mobile,"MOBILE READBACK DIFFERS // REFRESH")
        elif key=="link" and wired_edit:
            require(saved["link"]==expected_wired and wired_link.raw_wake_password(current)==expected_wake_password,"ETHERNET READBACK DIFFERS // REFRESH")
        elif key=="link" and expected_team is not None:
            require(saved["link"]==expected_team and team_link.config_source(current)==expected_team_config,"TEAM READBACK DIFFERS // REFRESH")
        elif key=="link" and expected_bridge is not None:
            require(saved["link"]==expected_bridge,"BRIDGE READBACK DIFFERS // REFRESH")
        elif key=="link" and wg_edit:
            require(saved["link"]==expected_wg,"WIREGUARD READBACK DIFFERS // REFRESH")
        elif key=="link" and ib_edit:
            require(saved["link"]==expected_ib,"INFINIBAND READBACK DIFFERS // REFRESH")
        elif key=="link" and expected_bond is not None:
            require(saved["link"]==expected_bond,"BOND READBACK DIFFERS // REFRESH")
            require(value(current.get("bond",{}),"options",{})==value(settings.get("bond",{}),"options",{}),"BOND OPTIONS READBACK DIFFERS // REFRESH")
        elif key=="link" and virtual_edit:
            require(virtual_link.summary(current)==expected_virtual,"VIRTUAL LINK READBACK DIFFERS // REFRESH")
        elif key in {"general","link","ipv4Options","ipv6Options"}:
            actual=saved[key]
            for field,want in expected.items():
                if key=="general" and field in {"confirmAllUsers","confirmVpn","confirmZone"}:continue
                if key=="link" and field in {"bssid","macAddress","clonedMac"} and wifi_mac(want):want=want.upper()
                require(actual.get(field)==want,"GEAR SETTINGS READBACK DIFFERS // REFRESH")
        else:
            require(saved[key]["method"]==expected["method"] and saved[key]["ignoreAutoDns"]==expected["ignoreAutoDns"],"IP READBACK DIFFERS // REFRESH")
            require([str(ipaddress.ip_interface(x)) for x in saved[key]["addresses"]]==[str(ipaddress.ip_interface(x)) for x in expected["addresses"]],"ADDRESS READBACK DIFFERS // REFRESH")
            require([str(ipaddress.ip_address(x)) for x in saved[key]["dns"]]==[str(ipaddress.ip_address(x)) for x in expected["dns"]],"DNS READBACK DIFFERS // REFRESH")
            require((str(ipaddress.ip_address(saved[key]["gateway"])) if saved[key]["gateway"] else "")==(str(ipaddress.ip_address(expected["gateway"])) if expected["gateway"] else ""),"GATEWAY READBACK DIFFERS // REFRESH")
            for field in {"dnsSearch","dhcpId","routes","privacy","addrGenMode"} & set(expected):
                require(saved[key].get(field)==expected_ip[key].get(field),"IP ADVANCED READBACK DIFFERS // REFRESH")
    return {"ok":True,"notice":"SAVED PROFILE // NEXT CONNECTION USES SETTINGS","profile":saved}

def main():
    try:
        line=sys.stdin.buffer.readline(MAX_PAC_FRAME+1)
        require(len(line)<=MAX_PAC_FRAME and line.endswith(b"\n"),"INVALID REQUEST FRAME")
        request=json.loads(line)
        if len(line)>MAX_FRAME:
            draft=request.get("draft") if isinstance(request,dict) and request.get("action") in {"edit","create-profile"} else None
            proxy=draft.get("proxy") if isinstance(draft,dict) else None
            require(isinstance(proxy,dict) and "pacScript" in proxy and valid_pac_text(proxy["pacScript"]),"INVALID REQUEST FRAME")
            # Strip the large field and prove every unrelated field still
            # fits the ordinary request budget.
            rest=dict(request,draft=dict(draft,proxy={k:v for k,v in proxy.items() if k!="pacScript"}))
            require(len(json.dumps(rest,ensure_ascii=False,separators=(",",":")).encode("utf-8"))+1<=MAX_FRAME,"INVALID REQUEST FRAME")
        result=execute(request,Native())
    except (Refused,quarantine.QuarantineError) as e: result={"ok":False,"notice":str(e)}
    except (GLib.Error, ValueError, TypeError, KeyError, AttributeError, OSError):
        result={"ok":False,"notice":"NETWORKMANAGER REQUEST REFUSED OR OUTCOME UNKNOWN // REFRESH"}
    print(json.dumps(result,ensure_ascii=True,separators=(",",":")))

if __name__=="__main__": main()
