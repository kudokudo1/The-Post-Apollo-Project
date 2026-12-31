"""Disposable actual GTK chooser automation; production helper unchanged."""
from pathlib import Path
import sys
root,work=map(Path,sys.argv[1:]);valid=work/"selected.json";invalid=work/"invalid.json";marker=work/"team-selection-count"
valid.write_text('{"runner":{"name":"activebackup"},"extra":{"imported":true}}\n',encoding="utf-8");invalid.write_text('{"duplicate":1,"duplicate":2}')
original=(root/"scripts/network/team_json_picker.py").read_text()
automation=f'''
        from pathlib import Path
        from gi.repository import GLib
        marker=Path({str(marker)!r})
        count=int(marker.read_text()) if marker.exists() else 0
        marker.write_text(str(count+1))
        selected={str(valid)!r} if count==0 else {str(invalid)!r}
        selected_once=False
        def select_fixture():
            nonlocal selected_once
            if count==1:
                dialog.response(Gtk.ResponseType.CANCEL);return False
            if not selected_once:
                selected_once=dialog.set_filename(selected);return True
            if dialog.get_filename()!=selected:return True
            dialog.response(Gtk.ResponseType.OK);return False
        GLib.timeout_add(200,select_fixture)
'''
needle='        try:path=dialog.get_filename() if dialog.run()'
assert needle in original
(work/"candidate/scripts/network/team_json_picker.py").write_text(original.replace(needle,automation+needle))
