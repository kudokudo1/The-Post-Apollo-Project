"""Actual installed OpenVPN provider Static Key form normalization, no AddConnection."""
from pathlib import Path
import sys,tempfile
sys.path.insert(0,str(Path(__file__).resolve().parents[2]/"scripts/network"))
import vpn_editor as editor
def run():
    Gtk=editor.gtk_init()
    with tempfile.TemporaryDirectory() as d:
        file=Path(d)/"fixture.key"
        # Structurally shaped public all-zero fixture; never connect/use as key.
        blob=(b"-----BEGIN OpenVPN Static key V1-----\n"+(b"00"*16+b"\n")*16+
              b"-----END OpenVPN Static key V1-----\n")
        file.write_bytes(blob)
        candidate=editor.make_connection("vpn-openvpn")
        vpn=candidate.get_setting_vpn()
        for k,v in {"remote":"vpn.example.invalid","connection-type":"static-key","static-key":str(file),
                    "static-key-direction":"1","remote-ip":"10.0.0.1","local-ip":"10.0.0.2"}.items():
            vpn.add_data_item(k,v)
        plugin,host,widget=editor.plugin_editor(Gtk,"vpn-openvpn",candidate)
        normalized=editor.clone(candidate)
        assert host.update_connection(normalized)
        prepared,material=editor.prepare_create("vpn-openvpn",normalized,"Fixture Static Key")
        data=editor.vpn_data(prepared)
        assert data["static-key"]==str(file) and data["static-key-direction"]=="1"
        assert material=={"static-key":blob}
        assert not prepared.get_setting_connection().get_autoconnect()
        assert list(Path(d).iterdir())==[file] # Review did not write any material
    print("VPN_STATIC_KEY_PROVIDER_PASS actual native provider exact read/prepare only")
if __name__=="__main__":run()
