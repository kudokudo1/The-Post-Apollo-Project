"""Automate only the real selection within the disposable candidate."""
from pathlib import Path
import sys
root,work=map(Path,sys.argv[1:])
valid=work/"selected.pac";invalid=work/"invalid.pac";marker=work/"pac-selection-count"
valid.write_text('function FindProxyForURL(url, host) {\n  return "DIRECT";\n}\n// synthetic π\n',encoding="utf-8")
invalid.write_bytes(b"\xff")
import shutil
helper='pac_script_picker.py'
shutil.copy2(root/"scripts/network"/helper,work/"candidate/scripts/network"/helper)
