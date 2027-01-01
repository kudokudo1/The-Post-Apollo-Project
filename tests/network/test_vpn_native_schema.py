import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[2]/"scripts/network"))
from vpn_native_schema import SCHEMAS,validate
for family,fields in SCHEMAS.items():
    assert len({field["key"] for field in fields})==len(fields), family
    assert all(field["key"] and field["label"] and "group" in field for field in fields)
    required={f["key"]:"fixture.invalid" for f in fields if f.get("required")}
    validate(fields,required)
    for invalid in ({"not-an-admitted-key":"x"}, dict(required,**{next(iter(required)):"a\nb"})):
        try:validate(fields,invalid)
        except ValueError:pass
        else:raise AssertionError("invalid field")
    for f in fields:
        if f["kind"]=="secret" or f["kind"]=="path" and not f.get("editableExisting"):
            try:validate(fields,{f["key"]:"fixture"},True)
            except ValueError:pass
            else:raise AssertionError("existing credential mutation admitted")
        elif f["kind"]=="number":
            try:validate(fields,{f["key"]:str(f["maximum"]+1)},True)
            except ValueError:pass
            else:raise AssertionError("range")
def refuse(family,values,editing=False):
    try:validate(SCHEMAS[family],values,editing)
    except ValueError:return
    raise AssertionError("conditional/custody field accepted")
refuse("openvpn",{"remote":"vpn.example.invalid","connection-type":"tls","username":"fixture"})
refuse("openvpn",{"remote":"vpn.example.invalid","connection-type":"password","password":"fictional"})
validate(SCHEMAS["openvpn"],{"remote":"vpn.example.invalid","connection-type":"password","password-flags":"0","password":"fictional"})
refuse("openvpn",{"connection-type":"password"},True)
refuse("ssh",{"remote":"fixture","remote-ip":"10.0.0.1","local-ip":"10.0.0.2","netmask":"255.255.255.0","remote-ip-6":"::1"})
refuse("vpnc",{"IPSec gateway":"fixture","IPSec ID":"fixture","CA-File":"/fixture"})
validate(SCHEMAS["vpnc"],{"IPSec gateway":"fixture","IPSec ID":"fixture","IKE Authmode":"hybrid","CA-File":"/fixture"})
refuse("openvpn",{"remote":"fixture","tls-name-mode":"name"})
refuse("openvpn",{"remote":"fixture","tls-auth-mode":"tls-crypt"})
refuse("openvpn",{"remote":"fixture","allow-compression":"yes"})
refuse("openvpn",{"remote":"fixture","ping-exit":"10","ping-restart":"10"})
validate(SCHEMAS["openvpn"],{"remote":"fixture","tls-name-mode":"name","tls-name-value":"fixture.invalid","tls-auth-mode":"tls-crypt","tls-crypt":"/fixture","allow-compression":"asym","compression-choice":"lz4-v2"})
refuse("openvpn",{"remote":"fixture","crl-mode":"directory"})
refuse("openvpn",{"remote":"fixture","crl-mode":"file","crl-verify-file":"/fixture","crl-verify-dir":"/fixture-directory"})
validate(SCHEMAS["openvpn"],{"remote":"fixture","crl-mode":"directory","crl-verify-dir":"/fixture-directory"})
print("VPN_NATIVE_SCHEMA_PASS exact conditional and secret storage")
