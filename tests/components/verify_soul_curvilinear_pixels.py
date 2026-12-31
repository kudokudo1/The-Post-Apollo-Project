from pathlib import Path
from PIL import Image, ImageChops
import sys
out=Path(sys.argv[1])
four=Image.open(out/"snap-four-curved.png").convert("RGBA").getchannel("A")
five=Image.open(out/"snap-five-curved.png").convert("RGBA").getchannel("A")
assert four.size==five.size and four.width>=50
for image in (four,five):
    hist=image.histogram()
    assert hist[0]>100 and sum(hist[1:])>500
assert sum(five.histogram()[1:])>sum(four.histogram()[1:])
assert ImageChops.difference(four,five).getbbox() is not None
print("SOUL_CURVILINEAR_PIXELS_PASS")
