"""Exact approved V11 geometry and narrow generic affirmation rollout."""
from pathlib import Path
from xml.etree import ElementTree as ET
import re, hashlib

root=Path(__file__).resolve().parents[2]
asset=root/'assets/icons/confirm-star-cuff.svg'
assert hashlib.sha256(asset.read_bytes()).hexdigest()=='237a88365d488d1c2dd06a6ed61584e76f5df6061180adb915ab10fa5879bdb0'
expected=ET.parse(asset).getroot()
native=(root/'components/ConfirmationArtwork.qml').read_text()
paths=[p.attrib['d'] for p in expected.iter('{http://www.w3.org/2000/svg}path')]
assert expected.attrib['viewBox']=='0 -6 76 76'
assert re.findall(r'PathSvg\s*\{ path: "([^"]+)"',native)==paths
assert 'width: 53; height: 64; clip: true' in native
assert 'x: -5; y: 9' in native
assert 'strokeWidth: 2.8' in native and 'ShapePath.RoundCap' in native and 'ShapePath.OddEvenFill' in native
assert 'strokeColor: root.ink' in native and 'fillColor: root.ink' in native
button=(root/'components/ConfirmModeButton.qml').read_text()
assert 'ModeButton {' in button and 'Accessible.name: confirmationCaption' in button
assert 'if (button.enabled && button.interactive) button.triggered()' in button
assert 'onClicked:' not in button and 'Timer {' not in button
for path,object_name,guard in [
    ('widgets/SoulCanvasNewDialog.qml','soulNewOkay','enabled:!root.printPending;onTriggered:root.submit()'),
    ('widgets/SoulCanvasNewDialog.qml','soulNewPaperApply','interactive:hex.acceptableInput;onTriggered:if(hex.acceptableInput&&root.commitPaperChoice(paperDraft.selectedHex))colorPopup.close()'),
    ('widgets/SoulInlineTextEditor.qml','soulInlineTextApply','interactive:!!root.fields.text.trim();onTriggered:root.commitRequested()')]:
    text=(root/path).read_text()
    assert 'ConfirmModeButton{objectName:"'+object_name+'"' in text and guard in text
assert 'ModeButton{objectName:"soulColorSetConfirm"' in (root/'widgets/SoulPaneFourModeOne.qml').read_text()
print('PASS exact V11 native geometry, caption/guard and non-destructive-only rollout',hashlib.sha256(asset.read_bytes()).hexdigest())
