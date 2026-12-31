"""Native GSM/CDMA saved profile policy. No mobile operation or secret read."""
import re,unicodedata
import xml.etree.ElementTree as ET
from pathlib import Path
from gi.repository import GLib
class MobileRefused(Exception):pass
def require(ok,msg):
    if not ok:raise MobileRefused(msg)
def value(g,k,default=None):return g[k].unpack() if k in g else default
def text_ok(s,limit=512):
    return type(s) is str and len(s.encode("utf-8"))<=limit and not any(unicodedata.category(c) in {"Cc","Cf"} for c in s)
def apn_ok(s):return text_ok(s,100) and bool(re.fullmatch(r"[a-zA-Z0-9.-]*",s))
def initial_group(kind):
    require(kind in {"gsm","cdma"},"SELECT GSM OR CDMA")
    return {"auto-config":GLib.Variant("b",True)} if kind=="gsm" else {"number":GLib.Variant("s","#777")}
def summary(settings):
    c=settings.get("connection",{});kind=value(c,"type","")
    if kind not in {"gsm","cdma"} or kind not in settings:return {"applicable":False}
    g=settings[kind];flags=value(g,"password-flags",0)
    result={"applicable":True,"technology":kind,"number":value(g,"number","") or "","username":value(g,"username","") or "",
            "passwordFlags":flags,"passwordEditable":flags==0,"mtu":value(g,"mtu",0)}
    if kind=="gsm":
        pinflags=value(g,"pin-flags",0)
        result.update(apn=value(g,"apn","") or "",apnConfigured="apn" in g,networkId=value(g,"network-id","") or "",autoConfig=bool(value(g,"auto-config",False)),
                      allowRoaming=not value(g,"home-only",False),deviceId=value(g,"device-id","") or "",pinFlags=pinflags,pinEditable=pinflags==0,
                      simConstrained=bool(value(g,"sim-id","") or value(g,"sim-operator-id","") or value(g,"device-uid","")))
    return result
def edit(settings,draft,devices=()):
    info=summary(settings);require(info["applicable"],"MOBILE PROFILE REQUIRED")
    kind=info["technology"];g=settings[kind]
    fields={"username","password","mtu","number"} if kind=="cdma" else {"username","password","mtu","apn","autoConfig","networkId","allowRoaming","pin","deviceId","devicePath"}
    require(isinstance(draft,dict) and bool(draft) and set(draft)<=fields and any(k!="devicePath" for k in draft),"INAPPLICABLE MOBILE SETTINGS")
    require("devicePath" not in draft or "deviceId" in draft,"DEVICE SELECTION REQUIRES EXACT ID")
    for key in ("username","number"):
        if key in draft:
            val=draft[key];require(text_ok(val) and (key!="number" or bool(val.strip())),"INVALID MOBILE ACCOUNT OR DIAL NUMBER")
            if val:g[key]=GLib.Variant("s",val)
            else:g.pop(key,None)
    if "mtu" in draft:
        val=draft["mtu"];require(type(val) is int and 0<=val<=65535,"INVALID MOBILE MTU")
        g["mtu"]=GLib.Variant("u",val)
    if "password" in draft:
        require(info["passwordEditable"] and text_ok(draft["password"],1024) and bool(draft["password"]),"SYSTEM-SAVED MOBILE PASSWORD REPLACEMENT REQUIRED")
        g["password"]=GLib.Variant("s",draft["password"])
    if kind=="gsm":
        if "apn" in draft:
            apn=draft["apn"];require(apn_ok(apn),"INVALID ACCESS POINT NAME");g["apn"]=GLib.Variant("s",apn)
        if "networkId" in draft:
            net=draft["networkId"];require(type(net) is str and (not net or bool(re.fullmatch(r"\d{5,6}",net))),"NETWORK ID MUST BE MCC/MNC (5 OR 6 DIGITS)")
            if net:g["network-id"]=GLib.Variant("s",net)
            else:g.pop("network-id",None)
        if "autoConfig" in draft:
            require(type(draft["autoConfig"]) is bool,"INVALID AUTOMATIC APN SETTING")
            g["auto-config"]=GLib.Variant("b",draft["autoConfig"])
            # When explicitly enabling provider defaults, clear the APN only
            # if the caller did not also explicitly author an APN.
            if draft["autoConfig"] and "apn" not in draft:g.pop("apn",None)
        if "allowRoaming" in draft:
            require(type(draft["allowRoaming"]) is bool,"INVALID ROAMING SETTING")
            g["home-only"]=GLib.Variant("b",not draft["allowRoaming"])
        if "pin" in draft:
            require(info["pinEditable"] and type(draft["pin"]) is str and bool(re.fullmatch(r"\d{4,8}",draft["pin"])),"SYSTEM-SAVED SIM PIN REPLACEMENT REQUIRED (4–8 DIGITS)")
            g["pin"]=GLib.Variant("s",draft["pin"])
        if "deviceId" in draft:
            ident=draft["deviceId"];require(text_ok(ident,256),"INVALID MODEM IDENTIFIER")
            if ident and ident!=info["deviceId"]:
                choices=[r for r in devices if r.get("deviceId")==ident and r.get("gsm") is True and r.get("ready") is True]
                require(len(choices)==1 and choices[0].get("path")==draft.get("devicePath"),"SELECT EXACT OBSERVED GSM/LTE/5G MODEM")
            if ident:g["device-id"]=GLib.Variant("s",ident)
            else:g.pop("device-id",None)
def provider_catalog(path="/usr/share/mobile-broadband-provider-info/serviceproviders.xml"):
    # Local public provider APN database. Never import stored profile
    # passwords or provider default credentials; only names and internet APNs.
    try:
        file=Path(path)
        if file.stat().st_size>2*1024*1024:return []
        xml=ET.parse(file).getroot()
    except (OSError,ET.ParseError):return []
    result=[]
    for country in xml.findall("country"):
        code=country.get("code","")
        if not re.fullmatch(r"[a-z]{2}",code):continue
        title=country.findtext("name",code.upper())
        if not text_ok(title,128):title=code.upper()
        rows=[]
        for provider in country.findall("provider"):
            name=provider.findtext("name","")
            if not name or not text_ok(name,256):continue
            for apn in provider.findall("gsm/apn"):
                addr=apn.get("value","");usage=[u.get("type","") for u in apn.findall("usage")]
                if not addr or not apn_ok(addr) or usage and "internet" not in usage:continue
                plan=apn.findtext("name","")
                if not text_ok(plan,128):plan=""
                rows.append({"label":name+(" // "+plan if plan else "")+" // "+addr,"apn":addr})
        if rows:result.append({"id":code,"label":title,"plans":rows[:256]})
    return result[:256]
