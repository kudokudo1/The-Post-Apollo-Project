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
        for mode in fixture.MODE_LIST:
            family,_=fixture.editor.inventory.MODES[mode]
            values={
                "openconnect":{"gateway":"vpn.example.invalid","disable_udp":"yes","useragent":"FixtureNative","reported_os":"linux"},
                "openvpn":{"remote":"vpn.example.invalid","connection-type":"password","username":"fixture","ca":str(cert),"port":"1195","proto-tcp":"yes","auth":"SHA256","password-flags":"0","password":"fictional-native-secret"},
                "ssh":{"remote":"vpn.example.invalid","remote-ip":"10.0.0.1","local-ip":"10.0.0.2","netmask":"255.255.255.0","port":"2222","remote-dev":"2","no-tunnel-interface":"dummy0"},
                "vpnc":{"IPSec gateway":"vpn.example.invalid","IPSec ID":"fixture","Xauth username":"fixture","Vendor":"netscreen","NAT Traversal Mode":"force-natt","interface-name":"tun-fixture","DPD idle timeout (our side)":"0","vpnc-encryption":"secure"}
            }[family]
            read=native.run(request(mode))
            assert read["code"]=="READY" and read["fields"]
            reviewed,commit=native.run(request(mode,"review",values,name="Fixture "+mode))
            # No creation on Review. The exact candidate and materials are
            # held until an explicit commit by the caller.
            assert reviewed["code"]=="REVIEWED"
            assert commit()["code"]=="SAVED_INACTIVE",mode
        manager=fixture.p.Native()
        receipt={"id":fixture.OLD_ID,"owner":manager.owner,"path":fixture.EXISTING,"version":"7"}
        read=native.run(request("vpn-gp",receipt=receipt))
        assert read["name"]=="Fixture existing" and "fictional-legacy-secret" not in str(read)
        reviewed,commit=native.run(request("vpn-gp","review",{"gateway":"new.example.invalid"},receipt,"Fixture renamed"))
        assert reviewed["code"]=="REVIEWED" and commit()["code"]=="SAVED_EXISTING"
    print("NETWORK_VPN_NATIVE_PROVIDER_PASS exact native schema and inactive owner")
if __name__=="__main__":run()
