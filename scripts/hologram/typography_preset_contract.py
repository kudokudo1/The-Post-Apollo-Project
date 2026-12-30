"""Exact data-only reusable Typography recipe; no font installation/activation."""
import copy
import re

DOMAIN="authoring-typography"
KIND="hologram-typography"

def color(v):
    return type(v) is str and re.fullmatch(r"#[0-9A-F]{6}",v) is not None

def family(v):
    if type(v) is not str or not v.strip() or re.search(r"[\x00-\x1f\x7f-\x9f\u2028\u2029]",v):
        return False
    try:
        return len(v.encode("utf-16-le"))//2<=128
    except UnicodeError:
        return False

def integer(v,low,high):
    return type(v) is int and low<=v<=high

def normalize(doc,owner,saved=True):
    owner.require(owner.keys(doc,"version","id","revision","kind","font","ink","halo")
        and type(doc["version"]) is int and doc["version"]==1 and doc["kind"]==KIND
        and owner.valid_id(doc["id"]) and integer(doc["revision"],1 if saved else 0,2**53-1)
        and (saved or doc["revision"]==0),"INVALID_TYPOGRAPHY")
    font=doc["font"];ink=doc["ink"];halo=doc["halo"]
    owner.require(owner.keys(font,"kind","family","pixelSize","bold","italic")
        and font["kind"] in ("system-default","installed")
        and ((font["kind"]=="system-default" and font["family"]=="")
             or (font["kind"]=="installed" and family(font["family"])))
        and integer(font["pixelSize"],8,48) and type(font["bold"]) is bool
        and type(font["italic"]) is bool,"INVALID_TYPOGRAPHY_FONT")
    owner.require(owner.keys(ink,"plain","styled") and color(ink["plain"])
        and color(ink["styled"]),"INVALID_TYPOGRAPHY_INK")
    owner.require(owner.keys(halo,"mode","color","strengthPercent")
        and halo["mode"] in ("spectral","solid")
        and ((halo["mode"]=="spectral" and halo["color"] is None)
             or (halo["mode"]=="solid" and color(halo["color"])))
        and integer(halo["strengthPercent"],0,200),"INVALID_TYPOGRAPHY_HALO")
    return copy.deepcopy(doc)
