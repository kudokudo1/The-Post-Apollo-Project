"""Disposable actual selection automation; production helper unchanged."""
from pathlib import Path
import sys
root,work=map(Path,sys.argv[1:]);valid=work/"selected.json";invalid=work/"invalid.json";marker=work/"team-selection-count"
valid.write_text('{"runner":{"name":"activebackup"},"extra":{"imported":true}}\n',encoding="utf-8");invalid.write_text('{"duplicate":1,"duplicate":2}')
import shutil
helper='team_json_picker.py'
shutil.copy2(root/"scripts/network"/helper,work/"candidate/scripts/network"/helper)
