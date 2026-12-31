"""Automate only the real GTK dialog within the disposable candidate."""
from pathlib import Path
import sys
root,work=map(Path,sys.argv[1:])
valid=work/"selected.pac";invalid=work/"invalid.pac";marker=work/"pac-selection-count"
valid.write_text('function FindProxyForURL(url, host) {\n  return "DIRECT";\n}\n// synthetic π\n',encoding="utf-8")
invalid.write_bytes(b"\xff")
original=(root/"scripts/network/pac_script_picker.py").read_text()
automation=f"""
    from gi.repository import GLib
    marker=Path({str(marker)!r})
    count=int(marker.read_text()) if marker.exists() else 0
    marker.write_text(str(count+1))
    selected={str(valid)!r} if count==0 else {str(invalid)!r}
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
needle='    try:\n        return dialog.get_filename() if dialog.run()'
assert needle in original
(work/"candidate/scripts/network/pac_script_picker.py").write_text(original.replace(needle,automation+needle))
