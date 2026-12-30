"""Create a disposable normalized PNG through the actual Soul owner."""
from pathlib import Path
import importlib.util,io,json
from PIL import Image
path=Path(__file__).resolve().parents[2]/"scripts/soul/canvas_archive.py"
spec=importlib.util.spec_from_file_location("canvas_archive",path);owner=importlib.util.module_from_spec(spec);spec.loader.exec_module(owner)
img=Image.new("RGBA",(320,240),(0,0,255,255));img.paste((255,0,0,255),(0,0,160,240))
raw=io.BytesIO();img.save(raw,"PNG");print(json.dumps(owner.admit_picture(raw.getvalue())))
