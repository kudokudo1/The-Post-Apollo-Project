"""Instrument real GTK responses only in private candidate; external files are explicit."""
from pathlib import Path
import subprocess
import sys
root,work=map(Path,sys.argv[1:])
cfg=work/"Fixture.ovpn"
subprocess.run(["openssl","req","-x509","-newkey","rsa:2048","-days","1","-nodes","-subj","/CN=fixture.invalid",
                "-keyout",str(work/"key.pem"),"-out",str(work/"ca.pem")],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL,check=True)
cfg.write_text("client\ndev tun\nproto udp\nremote vpn.example.invalid 1194\nca /unselected/ca.pem\ncert /unselected/cert.pem\nkey /unselected/key.pem\n")
marker=work/"vpn-review-count"
source=(root/"scripts/network/vpn_import.py").read_text()
source=source.replace("    select.show_all()", """    select.show_all()
    combo.set_active_id("openvpn")
    GLib.timeout_add(300,lambda:(select.response(Gtk.ResponseType.OK),False)[1])""")
source=source.replace('    try:\n        path=picker.get_filename()',f'''    def select_fixture():
        if picker.get_filename()!={str(cfg)!r}:
            picker.set_filename({str(cfg)!r})
            return True
        picker.response(Gtk.ResponseType.OK)
        return False
    GLib.timeout_add(300,select_fixture)
    try:
        path=picker.get_filename()''')
source=source.replace('            try:\n                choice=dependency.get_filename()',f'''            selected_file=str(Path({str(work)!r})/("key.pem" if key=="key" else "ca.pem"))
            def select_dependency():
                if dependency.get_filename()!=selected_file:
                    dependency.set_filename(selected_file)
                    return True
                dependency.response(Gtk.ResponseType.OK)
                return False
            GLib.timeout_add(300,select_dependency)
            try:
                choice=dependency.get_filename()''')
source=source.replace('    try:\n        approved=review.run()',f'''    marker=Path({str(marker)!r})
    count=int(marker.read_text()) if marker.exists() else 0
    marker.write_text(str(count+1))
    assert not list((Path(os.environ["XDG_DATA_HOME"])/"networkmanagement/certificates/nm-openvpn").glob("post-apollo-*"))
    GLib.timeout_add(800,lambda:(review.response(Gtk.ResponseType.CANCEL if count==0 else Gtk.ResponseType.OK),False)[1])
    try:
        approved=review.run()''')
(work/"candidate/scripts/network/vpn_import.py").write_text(source)
