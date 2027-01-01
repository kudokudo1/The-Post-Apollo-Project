"""Only automate actual installed GTK widget responses inside disposable UI clone."""
from pathlib import Path
import subprocess
import sys
root,work=map(Path,sys.argv[1:])
cert=work/"ca.pem"
subprocess.run(["openssl","req","-x509","-newkey","rsa:2048","-days","1","-nodes","-subj","/CN=fixture.invalid","-keyout",str(work/"key.pem"),"-out",str(cert)],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL,check=True)
source=(root/"scripts/network/vpn_editor.py").read_text()
# Explicit fourth-launch failure before GTK map, in this disposable clone only.
source=source.replace("    Gtk=gtk_init()",f'''    probe=Path({str(work/"vpn-editor-count")!r})
    if probe.exists() and int(probe.read_text())>=3:return "EDITOR_UNAVAILABLE"
    Gtk=gtk_init()''')
source=source.replace("    dialog.show_all()",f'''    dialog.show_all()
    sys.path.insert(0,{str(root/"tests/network")!r})
    from test_vpn_manual_native import fill
    marker=Path({str(work/"vpn-editor-count")!r})
    count=int(marker.read_text()) if marker.exists() else 0
    marker.write_text(str(count+1))
    fill(Gtk,mode,widget,{str(cert)!r},"new.example.invalid" if receipt else "vpn.example.invalid")
    name.set_text("Fixture renamed" if receipt else "Fixture "+mode)
    GLib.timeout_add(700,lambda:(dialog.response(Gtk.ResponseType.CANCEL if count==0 else Gtk.ResponseType.OK),False)[1])''')
source=source.replace('            try:approved=review.run()', '''            GLib.timeout_add(700,lambda:(review.response(Gtk.ResponseType.OK),False)[1])
            try:approved=review.run()''')
(work/"candidate/scripts/network/vpn_editor.py").write_text(source)
