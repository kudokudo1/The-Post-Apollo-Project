"""Instrument only actual Gtk dialog responses in a private fixture copy."""
from pathlib import Path
import sys
root, work = map(Path,sys.argv[1:])
cfg=work/"Fixture.pcf"
cfg.write_text("[main]\nDescription=Fixture\nHost=vpn.example.invalid\nGroupName=fictional\nUsername=fixture\nGroupPwd=fictional-only\n")
marker=work/"vpn-review-count"
source=(root/"scripts/network/vpn_import.py").read_text()
source=source.replace("    select.show_all()", """    select.show_all()
    combo.set_active_id("vpnc")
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
source=source.replace('    try:\n        approved=review.run()',f'''    marker=Path({str(marker)!r})
    count=int(marker.read_text()) if marker.exists() else 0
    marker.write_text(str(count+1))
    GLib.timeout_add(800,lambda:(review.response(Gtk.ResponseType.CANCEL if count==0 else Gtk.ResponseType.OK),False)[1])
    try:
        approved=review.run()''')
(work/"candidate/scripts/network/vpn_import.py").write_text(source)
