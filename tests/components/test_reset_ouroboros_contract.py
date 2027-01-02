"""Approved C10 SVG and dynamically tinted native rendering remain identical."""
from pathlib import Path
from xml.etree import ElementTree as ET
import re

root = Path(__file__).resolve().parents[2]
asset = ET.parse(root / 'assets/icons/reset-ouroboros.svg').getroot()
assert asset.attrib['viewBox'] == '0 0 64 64'
paths = [p.attrib['d'] for p in asset.iter('{http://www.w3.org/2000/svg}path')]
native = (root / 'components/ResetOuroborosArtwork.qml').read_text()
assert len(paths) == 7 and re.findall(r'PathSvg\s*\{ path: "([^"]+)"', native) == paths
assert 'ShapePath.OddEvenFill' in native
assert 'fillColor:root.ink' in native
button = (root / 'components/ResetButton.qml').read_text()
assert 'ActionButton {' in button and 'Accessible.name:label' in button
assert 'Controls.ToolTip.text:button.Accessible.name' in button and 'ink:button.foregroundColor' in button
assert 'onClicked:' not in button and 'onLeftClicked:' not in button
assert 'ResetButton' not in (root / 'components/ReloadButton.qml').read_text()
mode = (root/'components/ModeButton.qml').read_text()
assert "property bool resetArtwork: false" in mode
assert "active: modeButton.resetArtwork && !modeButton.customArtwork" in mode
assert "resetArtworkEnabled: !timew.stopwatchRunning" in (root/'widgets/TimeW.qml').read_text()
for name in ('StationMagickAstrologyPane.qml','StationMagickCelestialInstrument.qml'):
    assert 'resetArtworkEnabled:modelData.id==="reset"' in (root/'widgets/weather'/name).read_text()
for name in ('TimeSettingsPane.qml','TimeSettingsCompact.qml'):
    assert 'resetArtwork: modelData.reset === true' in (root/'widgets'/name).read_text()
print("C10 exact source artwork and separate Reset/Retry semantics pass")
