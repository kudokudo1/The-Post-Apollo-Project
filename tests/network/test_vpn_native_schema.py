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
        if f["kind"] in ("path","secret"):
            try:validate(fields,{f["key"]:"fixture"},True)
            except ValueError:pass
            else:raise AssertionError("existing credential mutation admitted")
        elif f["kind"]=="number":
            try:validate(fields,{f["key"]:str(f["maximum"]+1)},True)
            except ValueError:pass
            else:raise AssertionError("range")
print("VPN_NATIVE_SCHEMA_PASS")
