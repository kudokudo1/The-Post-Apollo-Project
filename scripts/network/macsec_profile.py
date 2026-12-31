"""MACsec profile projection/edits. No secret readback or activation authority."""
import re
from gi.repository import GLib

class MacsecRefused(Exception):
    pass

def need(ok,reason):
    if not ok:raise MacsecRefused(reason)
def get(g,k,d=None):return g[k].unpack() if k in g else d
def hexkey(v,lo,hi):
    return type(v) is str and lo<=len(v)<=hi and len(v)%2==0 and re.fullmatch(r"[0-9a-fA-F]+",v) is not None
def ifname(v):
    return type(v) is str and re.fullmatch(r"[A-Za-z0-9_.-]{1,15}",v) is not None and v not in {".",".."}
def mode(g):return get(g,"mode",0)
def allowed_secret(g):return get(g,"mka-cak-flags",0)==0 and "mka-cak" not in g
def applicable(settings):return get(settings.get("connection",{}),"type")=="macsec" and "macsec" in settings
def summary(settings):
    if not applicable(settings):return {"applicable":False}
    c=settings["connection"];g=settings["macsec"]
    name=get(c,"interface-name","") or "";parent=get(g,"parent","") or "";ckn=get(g,"mka-ckn","") or ""
    m=mode(g);validation=get(g,"validation",2);port=get(g,"port",1)
    safe=m in {0,1} and validation in {0,1,2} and type(port) is int and 1<=port<=65534
    return {"applicable":True,"editable":safe,"interfaceName":name if ifname(name) else "",
            "linkEditable":not settings.get("match") and not get(c,"controller","") and not get(c,"master",""),
            "parent":parent if type(parent) is str and len(parent)<=64 and re.fullmatch(r"[A-Za-z0-9_.:-]+",parent) else "",
            "mode":m,"ckn":ckn if hexkey(ckn,2,64) else "","validation":validation,"port":port,
            "encrypt":get(g,"encrypt",True),"cakEditable":safe and allowed_secret(g),
            "modeEditable":safe and allowed_secret(g)}
def eap_transition(settings):
    need(applicable(settings),"MACSEC NOT APPLICABLE")
    g=settings["macsec"]
    need(mode(g)==0 and allowed_secret(g) and "802-1x" not in settings,"MACSEC SECURITY MODE OR CREDENTIAL OWNER REQUIRES ADVANCED EDITOR")
    g["mode"]=GLib.Variant("i",1);g.pop("mka-ckn",None);g.pop("mka-cak-flags",None)
def stage_edit(settings,draft,validate_parent):
    need(applicable(settings),"MACSEC NOT APPLICABLE")
    g=settings["macsec"];c=settings["connection"];info=summary(settings)
    fields={"interfaceName","parent","parentPath","parentKind","parentVersion","mode","ckn","cak","validation","port","encrypt","confirmReplaceSecurity"}
    need(type(draft) is dict and bool(draft) and set(draft)<=fields and info["editable"],"INVALID OR ADVANCED MACSEC SETTINGS")
    need(not (set(draft)&{"parentPath","parentKind","parentVersion"}) or "parent" in draft,"INVALID MACSEC PARENT RECEIPT")
    if "interfaceName" in draft:
        need(info["linkEditable"],"ADVANCED MACSEC INTERFACE SETTINGS REQUIRE ADVANCED EDITOR")
        need(ifname(draft["interfaceName"]),"INVALID MACSEC INTERFACE NAME")
        c["interface-name"]=GLib.Variant("s",draft["interfaceName"])
    if "parent" in draft:
        need(info["linkEditable"],"ADVANCED MACSEC PARENT SETTINGS REQUIRE ADVANCED EDITOR")
        validate_parent(settings,draft)
        g["parent"]=GLib.Variant("s",draft["parent"])
    need(get(g,"parent","")!=get(c,"interface-name","") or not get(g,"parent",""),"MACSEC PARENT CANNOT BE THIS INTERFACE")
    old=mode(g);target=draft.get("mode",old)
    need(type(target) is int and target in {0,1},"INVALID MACSEC KEY MODE")
    if target!=old:
        need(target==0 and draft.get("confirmReplaceSecurity") is True and allowed_secret(g),"USE 802.1X TO CONFIGURE EAP OR CONFIRM PSK REPLACEMENT")
        eap=settings.get("802-1x",{})
        need(bool(eap) and all(get(eap,k,0)==0 for k in eap if k.endswith("-flags")),"EXTERNALLY MANAGED 802.1X CREDENTIALS REQUIRE ADVANCED EDITOR")
        need(hexkey(draft.get("cak"),32,32) and hexkey(draft.get("ckn"),2,64),"ENTER NEW MACSEC CAK AND CKN")
        settings.pop("802-1x",None);g["mode"]=GLib.Variant("i",0)
    if "ckn" in draft:
        need(target==0 and hexkey(draft["ckn"],2,64),"CKN MUST BE 2–64 EVEN HEXADECIMAL CHARACTERS IN PSK MODE")
        g["mka-ckn"]=GLib.Variant("s",draft["ckn"].lower())
    if "cak" in draft:
        need(target==0 and allowed_secret(g) and hexkey(draft["cak"],32,32),"CAK MUST BE 32 HEXADECIMAL CHARACTERS AND SYSTEM-SAVED")
        g["mka-cak"]=GLib.Variant("s",draft["cak"].lower())
    if "validation" in draft:
        need(type(draft["validation"]) is int and draft["validation"] in {0,1,2},"INVALID MACSEC VALIDATION")
        g["validation"]=GLib.Variant("i",draft["validation"])
    if "port" in draft:
        need(type(draft["port"]) is int and 1<=draft["port"]<=65534,"INVALID MACSEC SCI PORT")
        g["port"]=GLib.Variant("i",draft["port"])
    if "encrypt" in draft:
        need(type(draft["encrypt"]) is bool,"INVALID MACSEC ENCRYPTION")
        g["encrypt"]=GLib.Variant("b",draft["encrypt"])
