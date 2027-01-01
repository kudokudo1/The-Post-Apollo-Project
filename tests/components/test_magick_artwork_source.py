#!/usr/bin/env python3
"""Exact approved vectors, native cursor cadence and actual route census."""
from pathlib import Path
from xml.etree import ElementTree as ET
import json,re
root=Path(__file__).resolve().parents[2]
def read(path):return (root/path).read_text()
asset=root/"assets/icons/magick"
policy=read("components/MagickSparkPolicy.js")
extract=lambda name:json.loads(re.search(r"const "+name+r"=Object.freeze\((.*?)\);",policy,re.S).group(1))
roles=extract("DEFAULT");palette=extract("PALETTE");fragments=extract("FRAGMENTS")
assert roles==["yellow","orange","rose","rose","magenta","cream","rose","orange","yellow","orange","cream","orange"]
assert palette=={"yellow":"#F2BE4E","orange":"#ED981A","magenta":"#C74EC7","rose":"#C94375","cream":"#FFF4DC"}
default=ET.parse(asset/"default.svg").getroot();base=ET.parse(asset/"base.svg").getroot()
group=next(e for e in default if e.get("id")=="music-station-sparks")
for i,(child,role,fragment) in enumerate(zip(group,roles,fragments),1):
    assert child.get("fill")==palette[role] and child.get("data-soul-role")==role
    mask=ET.parse(asset/f"spark-{i:02}-mask.svg").getroot()
    native=ET.fromstring(fragment.replace("INK","#FFFFFF"))
    assert ET.tostring(native)==ET.tostring(mask[0])
    assert native.get("transform")==group.get("transform")
    child.attrib.pop("data-soul-role");child.attrib.pop("id");child.set("fill","#FFFFFF")
    assert ET.tostring(child)==ET.tostring(native[0])
default.remove(group)
for ident in ("actual-wand-silhouette","thin-continuous-swoosh","broad-swept-trail"):
    a=next(e for e in default.iter() if e.get("id")==ident)
    b=next(e for e in base.iter() if e.get("id")==ident)
    assert ET.tostring(a)==ET.tostring(b)
# Every state is an exact four-fill change. No cream/orange sweep or star
# pigment changes; the masks contain just those structural source contours.
states={"hover":"#ED981A","active":"#C74EC7","press":"#1B0623"}
for stem in ("base","default"):
    original=(asset/(stem+".svg")).read_text()
    assert original.count('fill="#E0E8EB"')==4
    for state,ink in states.items():
        assert (asset/(stem+"-"+state+".svg")).read_text()==original.replace('fill="#E0E8EB"',f'fill="{ink}"')
white=[e for e in base.iter() if e.get("fill")=="#E0E8EB"]
assert len(white)==4
for state in ("hover","active"):
    glow=ET.parse(asset/f"wand-glow-{state}.svg").getroot()
    assert len(glow)==4
    for a,b in zip(white,glow):
        expected=dict(a.attrib);expected["fill"]=states[state]
        assert a.tag==b.tag and expected==b.attrib
assert 'radius:VisualLanguage.textHashRadius' in read("components/MagickArtwork.qml")
for owner in ("components/ModeButton.qml","widgets/CameraW.qml","widgets/SoulPaneOneContents.qml"):
    assert "wandState" in read(owner) and "wandGlowState" in read(owner)
assert "Apache License" in (asset/"LICENSE-NOTO-EMOJI.txt").read_text()
cursor=read("services/input/SoulCursorTheme.py")
assert "POSES = 78" in cursor and "DELAY_MS = 33" in cursor
clock=read("components/MagickSparkClock.qml")
assert "interval:198;repeat:true" in clock and "running:clock.activeCount>0" in clock
assert clock.count("Timer {")==1 and "Timer {" not in read("components/MagickArtwork.qml")
assert "singleton MagickSparkClock 1.0 MagickSparkClock.qml" in read("components/qmldir")
assert "MagickArtwork 1.0 MagickArtwork.qml" in read("components/qmldir")
mounts={
    "widgets/CreationStationSurface.qml":'magickArtwork:modelData.id==="textures"',
    "widgets/CreationStationInputPane.qml":'magickArtwork:!!pane.magickFontFamily',
    "widgets/CameraW.qml":'readonly property bool magickMode:modelData.id==="magick"',
    "widgets/SoulPaneModeStrip.qml":'magickArtwork:strip.paneId===6&&index===2',
    "widgets/SoulPaneOneContents.qml":'==="Magick FX"?magickIcon:drawingIcon',
    "widgets/weather/StationSubjectRail.qml":'magickArtwork:modelData.id==="magick"',
    "widgets/weather/StationWorkspaceFamilyRail.qml":'magickArtwork:modelData.id==="magick"',
    "widgets/weather/StationWorkspaceSurface.qml":'magickArtwork:modelData.path==="home/magick"',
    "widgets/weather/StationSubjectNavigator.qml":'magickArtwork:modelData.path==="magick"||modelData.path==="magick/planetary"',
}
for path,needle in mounts.items():assert needle in read(path),path
assert read("widgets/weather/StationSubjectNavigator.qml").count(mounts["widgets/weather/StationSubjectNavigator.qml"])==3
# Distinct functional selection wand and Music Creation Station identity.
assert 'name==="Magick Wand"?"wand"' in read("widgets/SoulPaneOneContents.qml")
assert "MagickArtwork" not in read("modules/MusicCreationStationDock.qml")
assert '"id":"magick","label":"Magick","path":"icons/magick/default.svg"' in read("widgets/CreationStationIconInventory.js")
# Compact is explicitly opt-in at the two Soul owners; the existing
# full constellation and canonical state masters stay exact.
slots=extract("COMPACT_SLOTS")
assert len(slots)==4 and [s[3] for s in slots]==["yellow","orange","rose","magenta"]
compact=(asset/"compact-base.svg").read_text()
assert 'stroke="#E0E8EB"' in compact and 'stroke="#FF982B"' in compact and 'stroke="#FFF4DC"' in compact
for state,ink in states.items():
    assert (asset/f"compact-base-{state}.svg").read_text()==compact.replace('stroke="#E0E8EB"',f'stroke="{ink}"')
for state in ("hover","active"):
    original=ET.fromstring(compact)
    structural=next(g for g in original.iter() if g.get("id")=="compact-structural-wand")
    structural.set("stroke",states[state])
    mask=ET.parse(asset/f"compact-wand-glow-{state}.svg").getroot()
    geometry=lambda e:(e.tag,e.attrib,[geometry(c) for c in e])
    assert len(mask)==1 and geometry(mask[0])==geometry(structural)
assert "property bool compactArtwork:false" in read("components/MagickArtwork.qml")
assert "property bool magickCompactArtwork: false" in read("components/ModeButton.qml")
assert "magickCompactArtwork:magickArtwork" in read("widgets/SoulPaneModeStrip.qml")
assert "compactArtwork:true" in read("widgets/SoulPaneOneContents.qml")
print("MAGICK_SOURCE_PASS exact default/masks/sweep, SC10J cadence, eleven genuine route variants")
