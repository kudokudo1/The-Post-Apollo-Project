"""Actual native synthetic UI capture, software and RHI, no user files."""
from pathlib import Path
import sys
from PIL import Image
root=Path(sys.argv[1])
for backend in ("software","rhi"):
    for name in ("trash-file-burn-idle","trash-final-burn-idle","trash-final-burn-armed","trash-archive-burn-idle","trash-bulk-burn-idle"):
        im=Image.open(root/backend/(name+".png")).convert("RGBA")
        pixels=list(im.getdata())
        assert sum(max(p[:3])<100 for p in pixels)>.55*len(pixels),(backend,name,"dark face")
        assert sum(r>150 and g>65 and b<130 for r,g,b,a in pixels)>=10,(backend,name,"warm flame")
        assert sum(g>140 and b>140 and r>100 and b>r+4 for r,g,b,a in pixels)>=5,(backend,name,"cool inner flame")
print("TRASH_CANONICAL_BURN_PIXELS_PASS dark face, actual two-color flame software and RHI")
