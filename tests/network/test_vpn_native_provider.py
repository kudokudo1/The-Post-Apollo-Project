"""Installed provider normalization through the native form adapter, using
the existing private inactive NM wire fixture; never real profiles."""
from pathlib import Path
import subprocess,tempfile
import test_vpn_manual_native as fixture
import vpn_native_editor as native
def request(mode,action="read",values=None,receipt=None,name="Fixture"):
    return dict(mode=mode,action=action,values=values or {},receipt=receipt,name=name)
def run():
    with tempfile.TemporaryDirectory() as d:
        cert=Path(d)/"ca.pem";key=Path(d)/"key.pem"
        subprocess.run(["openssl","req","-x509","-newkey","rsa:2048","-days","1","-nodes","-subj","/CN=fixture.invalid","-keyout",str(key),"-out",str(cert)],check=True,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
        # Review remembers directory identity, not contents. A substituted
        # directory is rejected before creating a profile.
        revocations=Path(d)/"revocations";revocations.mkdir()
        crl_values={"remote":"vpn.example.invalid","connection-type":"password","username":"fixture","ca":str(cert),
                    "crl-mode":"directory","crl-verify-dir":str(revocations)}
        reviewed,stale_dir=native.run(request("vpn-openvpn","review",crl_values,name="Fixture stale revocation"))
        assert reviewed["code"]=="REVIEWED"
        revocations.rename(Path(d)/"old-revocations");revocations.mkdir()
        try:stale_dir()
        except fixture.editor.Refused as e:assert str(e)=="CRL_DIRECTORY_CHANGED"
        else:raise AssertionError("substituted directory committed")
        for mode in fixture.MODE_LIST:
            family,_=fixture.editor.inventory.MODES[mode]
            values={
                "openconnect":{"gateway":"vpn.example.invalid","disable_udp":"yes","useragent":"FixtureNative","reported_os":"linux"},
                "openvpn":{**crl_values,"port":"1195","proto-tcp":"yes","auth":"SHA256","password-flags":"0","password":"fictional-native-secret"},
                "ssh":{"remote":"vpn.example.invalid","remote-ip":"10.0.0.1","local-ip":"10.0.0.2","netmask":"255.255.255.0","port":"2222","remote-dev":"2","no-tunnel-interface":"dummy0"},
                "vpnc":{"IPSec gateway":"vpn.example.invalid","IPSec ID":"fixture","Xauth username":"fixture","Vendor":"netscreen","NAT Traversal Mode":"force-natt","interface-name":"tun-fixture","DPD idle timeout (our side)":"0","vpnc-encryption":"secure"}
            }[family]
            read=native.run(request(mode))
            assert read["code"]=="READY" and read["fields"]
            reviewed,commit=native.run(request(mode,"review",values,name="Fixture "+mode))
            # No creation on Review. The exact candidate and materials are
            # held until an explicit commit by the caller.
            assert reviewed["code"]=="REVIEWED"
            if family=="openvpn":(revocations/"123").write_bytes(b"") # live updates permitted
            assert commit()["code"]=="SAVED_INACTIVE",mode
        # Exact existing OpenVPN profile replacement: old CA and stored
        # synthetic password remain. New explicit certificate is held at
        # Review, then versioned private material and inactive exact CAS.
        manager=fixture.p.Native()
        path=fixture.PATHS[fixture.MODE_LIST.index("vpn-openvpn")]
        settings,version=manager.read(path,[])
        original_data=fixture.p.value(settings["vpn"],"data")
        assert original_data["crl-verify-dir"]==str(revocations)
        old=Path(original_data["ca"])
        old_bytes=old.read_bytes()
        next_cert=Path(d)/"replacement.pem";next_key=Path(d)/"replacement-key.pem"
        subprocess.run(["openssl","req","-x509","-newkey","rsa:2048","-days","1","-nodes","-subj","/CN=replacement.invalid","-keyout",str(next_key),"-out",str(next_cert)],check=True,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
        replace_receipt={"id":fixture.p.value(settings["connection"],"uuid"),"owner":manager.owner,"path":path,"version":str(version)}
        reviewed,commit=native.run(request("vpn-openvpn","review",{"ca":str(next_cert)},replace_receipt,"Fixture replacement"))
        assert reviewed["code"]=="REVIEWED" and reviewed["materialCount"]==1
        assert old.read_bytes()==old_bytes
        assert commit()["code"]=="SAVED_EXISTING"
        updated,new_version=manager.read(path,[])
        replacement=Path(fixture.p.value(updated["vpn"],"data")["ca"])
        assert new_version>version and replacement!=old and replacement.read_bytes()==next_cert.read_bytes() and old.read_bytes()==old_bytes
        import json
        durable=json.loads((replacement.parent/"receipt.json").read_text())
        assert durable["phase"]=="saved" and durable["expectedVersion"]==version and durable["savedVersion"]==new_version
        fresh={**replace_receipt,"version":str(new_version)}
        reviewed,stale_commit=native.run(request("vpn-openvpn","review",{"ca":str(cert)},fresh,"Fixture stale material"))
        before=set(replacement.parent.parent.iterdir())
        reviewed,bump=native.run(request("vpn-openvpn","review",{},fresh,"Fixture renamed only"))
        assert bump()["code"]=="SAVED_EXISTING"
        try:stale_commit()
        except fixture.editor.Refused as e:assert str(e)=="STALE_PROFILE"
        else:raise AssertionError("old material review committed")
        assert set(replacement.parent.parent.iterdir())==before
        _,version_after_bump=manager.read(path,[])
        reviewed,unknown=native.run(request("vpn-openvpn","review",{"ca":str(cert)},{**fresh,"version":str(version_after_bump)},"Fixture unknown replacement"))
        try:unknown()
        except Exception:pass
        else:raise AssertionError("missing post-dispatch result treated as success")
        observed,_=manager.read(path,[])
        possibly_saved=Path(fixture.p.value(observed["vpn"],"data")["ca"])
        assert possibly_saved!=replacement and possibly_saved.read_bytes()==cert.read_bytes()
        assert json.loads((possibly_saved.parent/"receipt.json").read_text())["phase"]=="dispatching"
        assert replacement.exists() and old.exists()
        receipt={"id":fixture.OLD_ID,"owner":manager.owner,"path":fixture.EXISTING,"version":"7"}
        read=native.run(request("vpn-gp",receipt=receipt))
        assert read["name"]=="Fixture existing" and "fictional-legacy-secret" not in str(read)
        reviewed,commit=native.run(request("vpn-gp","review",{"gateway":"new.example.invalid"},receipt,"Fixture renamed"))
        assert reviewed["code"]=="REVIEWED" and commit()["code"]=="SAVED_EXISTING"
    print("NETWORK_VPN_NATIVE_PROVIDER_PASS exact native schema and inactive owner")
if __name__=="__main__":run()
