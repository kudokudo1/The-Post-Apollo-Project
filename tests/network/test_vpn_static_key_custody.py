"""Synthetic explicit Static Key path: canonical managed material, no NM bus."""
from pathlib import Path
import json,os,tempfile,sys
sys.path.insert(0,str(Path(__file__).resolve().parents[2]/"scripts/network"))
import vpn_import_material as owner
IDENTITY="01000000-0000-4000-8000-000000000001"
# Deliberately non-operational fictional header fixture. No real VPN secret.
STATIC=b"-----BEGIN OpenVPN Static key V1-----\nfictional-fixture\n-----END OpenVPN Static key V1-----\n"
class FakeVpn:
    def __init__(self,value):self.value=value
    def get_data_keys(self):return list(self.value)
    def get_data_item(self,key):return self.value[key]
class FakeConnection:
    def __init__(self,value):self.value=value
    def get_setting_vpn(self):return FakeVpn(self.value)
def refused(fn):
    try:fn()
    except owner.MaterialError:return
    raise AssertionError("unsafe material admitted")
with tempfile.TemporaryDirectory() as d:
    root=Path(d)
    source=root/"fixture.key";source.write_bytes(STATIC)
    refs=owner.refs(FakeConnection({"static-key":str(source),"static-key-direction":"1"}),"openvpn")
    assert refs=={"static-key":str(source)}
    assert owner.check_material("static-key",STATIC)==STATIC
    refused(lambda:owner.check_material("static-key",b"-----BEGIN OpenVPN tls-crypt-v2-----"))
    refused(lambda:owner.refs(FakeConnection({"static-key":"pkcs11:fixture"}),"openvpn"))
    custody=owner.Custody(IDENTITY,{"static-key":STATIC},refs,root)
    paths=custody.install();file=Path(paths["static-key"])
    assert file.read_bytes()==STATIC and file.stat().st_mode&0o777==0o600
    custody.abort();assert not file.exists()
    custody=owner.Custody(IDENTITY,{"static-key":STATIC},refs,root)
    file=Path(custody.install()["static-key"])
    custody.before_dispatch();custody.complete();custody.abort()
    assert file.read_bytes()==STATIC and source.read_bytes()==STATIC
    receipt=json.loads((file.parent/"receipt.json").read_text())
    assert receipt["phase"]=="saved" and receipt["profile"]==IDENTITY and str(source) not in str(receipt)
    other=owner.Custody(IDENTITY,{"static-key":STATIC},refs,root)
    refused(other.install);assert file.read_bytes()==STATIC
    assert owner.check_material("secret",STATIC)==STATIC # legacy compatibility
    replaced=STATIC.replace(b"fictional-fixture",b"fictional-replacement")
    replacement=owner.Custody(IDENTITY,{"static-key":replaced},refs,root,replacement_version=7)
    new=Path(replacement.install()["static-key"])
    assert new.parent!=file.parent and file.read_bytes()==STATIC
    replacement.abort();assert not new.exists() and file.exists()
    replacement=owner.Custody(IDENTITY,{"static-key":replaced},refs,root,replacement_version=7)
    new=Path(replacement.install()["static-key"])
    replacement.before_dispatch();replacement.complete(8);replacement.abort()
    assert new.read_bytes()==replaced and file.read_bytes()==STATIC
    receipt=json.loads((new.parent/"receipt.json").read_text())
    assert receipt["version"]==2 and receipt["expectedVersion"]==7 and receipt["savedVersion"]==8
    # Lost/unknown outcome preserves the exact new generation and original.
    unknown=owner.Custody(IDENTITY,{"static-key":replaced},refs,root,replacement_version=8)
    pending=Path(unknown.install()["static-key"]);unknown.before_dispatch();unknown.abort()
    assert pending.exists() and file.exists()
    assert json.loads((pending.parent/"receipt.json").read_text())["phase"]=="dispatching"
    refused(lambda:owner.Custody(IDENTITY,{"static-key":replaced},refs,root,replacement_version=-1))
print("VPN_STATIC_KEY_CUSTODY_PASS exact explicit profile, private file, cancel, retain, overwrite refusal")
