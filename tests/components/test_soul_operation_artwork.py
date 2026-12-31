from pathlib import Path
from xml.etree import ElementTree as ET
root=Path(__file__).resolve().parents[2]
def paths(path):
    return ET.parse(root/"assets/prism"/path).getroot().findall(".//{http://www.w3.org/2000/svg}path")
source=paths("soul-kudo-compact-active.svg")
assert len(source)==3
for name,color in (("cyan","#55CFCA"),("orange","#ED981A"),("magenta","#C74EC7")):
    target=paths(f"soul-kudo-compact-tool-{name}.svg")
    assert len(target)==len(source)
    for original,variant in zip(source,target):
        assert variant.attrib==dict(original.attrib,stroke=color)
print("SOUL_OPERATION_ARTWORK_PASS exact canonical Soul shape and stroke widths, recolor only")
