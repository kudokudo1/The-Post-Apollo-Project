"""A separate access-point workflow using the same native NM profile owner."""
import uuid
from gi.repository import GLib

def is_ap(settings, value):
    return value(settings.get("connection",{}),"type")=="802-11-wireless" and value(settings.get("802-11-wireless",{}),"mode")=="ap"

def admit_adapter(request, devices, require, *, idle=False):
    require(type(request) is dict and set(request)=={"path","name","permanentMac"},"SELECT EXACT HOTSPOT ADAPTER")
    matches=[d for d in devices if all(d.get(k)==v for k,v in request.items())]
    require(len(matches)==1 and matches[0].get("hotspotCapable") is True and matches[0].get("ready") is True,"AP / WPA2 CAPABLE MANAGED ADAPTER NOT AVAILABLE")
    require(bool(request["permanentMac"]),"ADAPTER PERMANENT IDENTITY UNAVAILABLE")
    require(not idle or matches[0].get("active") is False,"ADAPTER IN USE // DISCONNECT ITS CURRENT CONNECTION FIRST")
    return matches[0]

def build(request, device, require, ssid_text, valid_password):
    ssid=request["ssid"]
    try: raw=ssid.encode("utf-8") if type(ssid) is str else b""
    except UnicodeError: raw=b""
    require(bool(raw) and ssid_text(raw)==ssid,"SSID MUST BE 1–32 UTF-8 BYTES")
    require(request["security"]=="wpa-psk" and type(request["password"]) is str,"WPA2 PERSONAL REQUIRED // WPA3 AP CAPABILITY NOT EXPOSED")
    valid_password("wpa-psk",request["password"])
    v=GLib.Variant
    return {"connection":{"id":v("s",ssid),"uuid":v("s",str(uuid.uuid4())),"type":v("s","802-11-wireless"),"autoconnect":v("b",False),"interface-name":v("s",device["name"])},
            "802-11-wireless":{"ssid":v("ay",raw),"mode":v("s","ap"),"mac-address":v("ay",bytes.fromhex(device["permanentMac"].replace(":","")))},
            "802-11-wireless-security":{"key-mgmt":v("s","wpa-psk"),"proto":v("as",["rsn"]),"pairwise":v("as",["ccmp"]),"group":v("as",["ccmp"]),"psk":v("s",request["password"])},
            "ipv4":{"method":v("s","shared")},"ipv6":{"method":v("s","disabled")}}

def startable(settings, device, value, mac_read):
    con=settings["connection"];wifi=settings["802-11-wireless"];sec=settings.get("802-11-wireless-security",{})
    # An external profile must be explicitly pinned and free of unreviewed
    # secondaries. AP mode alone isn't sufficient to infer a secure hotspot.
    return (not value(con,"autoconnect",True) and not value(con,"secondaries",[]) and
            value(con,"interface-name")==device["name"] and mac_read(wifi,"mac-address")==device["permanentMac"] and
            value(settings.get("ipv4",{}),"method")=="shared" and value(sec,"key-mgmt")=="wpa-psk" and
            value(sec,"proto",[])==["rsn"] and value(sec,"pairwise",[])==["ccmp"] and value(sec,"group",[])==["ccmp"])
