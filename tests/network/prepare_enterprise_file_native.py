"""Instrument only a disposable selection copy with a synthetic local file."""
from pathlib import Path
import sys
root,work=map(Path,sys.argv[1:])
valid=work/"synthetic-ca.pem";marker=work/"enterprise-selection-count"
valid.write_bytes(b"synthetic CA selection witness; backend cert validity is tested separately")
import shutil
helper='enterprise_file_picker.py'
shutil.copy2(root/"scripts/network"/helper,work/"candidate/scripts/network"/helper)
