"""Instrument only a disposable GTK chooser copy with a synthetic local file."""
from pathlib import Path
import sys
root,work=map(Path,sys.argv[1:])
valid=work/"synthetic-ca.pem";marker=work/"enterprise-selection-count"
valid.write_bytes(b"synthetic CA selection witness; backend cert validity is tested separately")
original=(root/"scripts/network/enterprise_file_picker.py").read_text()
automation=f"""
    from gi.repository import GLib
    marker=Path({str(marker)!r})
    count=int(marker.read_text()) if marker.exists() else 0
    marker.write_text(str(count+1))
    selected={str(valid)!r}
    selected_once=False
    def select_fixture():
        nonlocal selected_once
        if count==1:
            dialog.response(Gtk.ResponseType.CANCEL)
            return False
        if not selected_once:
            selected_once=dialog.set_filename(selected)
            return True
        if dialog.get_filename()!=selected:
            return True
        dialog.response(Gtk.ResponseType.OK)
        return False
    GLib.timeout_add(200,select_fixture)
"""
needle='    try:return dialog.get_filename() if dialog.run()'
assert needle in original
(work/"candidate/scripts/network/enterprise_file_picker.py").write_text(original.replace(needle,automation+needle))
