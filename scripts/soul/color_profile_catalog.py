"""Bounded offline New Canvas catalog of real OS ICC assets, not bundled profiles."""
import hashlib
import json
import sys
from pathlib import Path
from color_profile_proof import load_icc
from color_profile_store import working_receipt
from cmyk_print import profile_label

# Fixed distribution-owned paths only. No recursive discovery of user files,
# network, implicit installation, display profile assignment or label guessing.
C = "/usr/share/color/icc/colord/"
G = "/usr/share/ghostscript/iccprofiles/"
H = "/usr/share/color/icc/ghostscript/"
U = "/usr/share/color/icc/"
ENTRIES = (
    ("adobe-rgb-compatible", "Adobe RGB compatible", "RGB", ((C+"AdobeRGB1998.icc", "adobe rgb"),(G+"a98.icc", "a98"),(H+"a98.icc", "a98"))),
    ("display-p3", "Display P3", "RGB", ((C+"DisplayP3.icc", "display p3"),(U+"DisplayP3.icc", "display p3"))),
    ("prophoto", "ProPhoto RGB", "RGB", ((C+"ProPhotoRGB.icc", "prophoto"),(G+"rommrgb.icc", "rommrgb"),(H+"rommrgb.icc", "rommrgb"))),
    ("rec709", "Rec. 709", "RGB", ((C+"Rec709.icc", "rec. 709"),)),
    ("smpte-c", "SMPTE-C RGB", "RGB", ((C+"SMPTE-C-RGB.icc", "smpte-c"),)),
    ("eci-rgb", "eciRGB v2", "RGB", ((U+"eciRGB_v2.icc", "ecirgb"),)),
    ("swop", "SWOP CMYK", "CMYK", ((G+"default_cmyk.icc", "swop"),(H+"default_cmyk.icc", "swop"),(U+"USWebCoatedSWOP.icc", "swop"))),
    ("iso-coated", "ISO Coated v2", "CMYK", ((U+"ISOcoated_v2_eci.icc", "iso coated"),)),
    ("japan-color", "Japan Color 2001 Coated", "CMYK", ((U+"JapanColor2001Coated.icc", "japan color"),)),
)

def inspect(entry, reader=load_icc):
    identity,label,space,paths=entry
    for path,required_name in paths:
        try:
            raw=reader(Path(path).as_uri())
            if space=="RGB":receipt=working_receipt(raw);name=receipt["name"]
            else:name=profile_label(raw)
            if required_name not in name.casefold():continue
            digest=hashlib.sha256(raw).hexdigest()
            return {"id":identity,"label":label,"space":space,"available":True,"name":name,"digest":digest},raw
        except Exception: # Uninstalled, malformed, inaccessible, unsafe or unsupported profile.
            continue
    return {"id":identity,"label":label,"space":space,"available":False,"name":"","digest":""},None

def list_profiles(reader=load_icc):
    return [inspect(entry,reader)[0] for entry in ENTRIES]

def resolve(selection,space,reader=load_icc):
    if type(selection) is not dict or set(selection)!={"id","digest"} or type(selection["id"]) is not str or type(selection["digest"]) is not str:
        raise ValueError("ICC CATALOG SELECTION REFUSED")
    entry=next((v for v in ENTRIES if v[0]==selection["id"] and v[2]==space),None)
    if entry is None:raise ValueError("ICC CATALOG SELECTION REFUSED")
    row,raw=inspect(entry,reader)
    if not row["available"] or row["digest"]!=selection["digest"]:
        raise ValueError("ICC CATALOG PROFILE CHANGED OR UNAVAILABLE")
    return raw

if __name__=="__main__":
    print(json.dumps({"ok":True,"profiles":list_profiles()},separators=(",",":")))
