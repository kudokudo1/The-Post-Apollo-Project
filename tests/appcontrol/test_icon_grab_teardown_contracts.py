from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
APP = ROOT / "widgets" / "AppControlW.qml"

text = APP.read_text()

assert text.count(".grabToImage(") >= 2

for icon in ("selectorAppIcon", "selectedAppIcon"):
    assert f"{icon}.Window.window === null" in text
    # The icon shadows' window guard is SafeDropShadow's (memory PR 2).
    assert f"safeSource: {icon}\n" in text

assert "function scheduleResample()" in text
assert text.count("scheduleResample();") >= 6

assert """onSourceChanged: {
                                // Keep an in-flight grab alive until the Canvas
                                // releases its temporary URL.
                                selectorAppIconBox.verifiedSource = "";""" in text

assert """onSourceChanged: {
                                            // Preserve an in-flight grab until its Canvas
                                            // consumer has released the temporary URL.
                                            selectedAppIconBox.authoritativeSource = "";""" in text

assert """SafeDropShadow {
                            anchors.fill: selectorAppIcon
                            safeSource: selectorAppIcon""" in text

assert """SafeDropShadow {
                                        anchors.fill: selectedAppIcon
                                        safeSource: selectedAppIcon""" in text

safe = (ROOT / "components" / "SafeDropShadow.qml").read_text()
assert "safeSource.Window.window !== null" in safe
assert "source: sourceAttached ? safeSource : null" in safe

# Both deferred cleanup closures pin their own Canvas and owner before
# returning to the event loop. A retired QML object must not be dereferenced.
for sampler, owner in (("selectorIconColorSampler","selectorAppIconBox"),
                       ("selectedIconColorSampler","selectedAppIconBox")):
    start=text.index(f"const sampler = {sampler};")
    end=text.index("});",start)
    cleanup=text[start:end]
    assert f"const owner = {owner};" in cleanup
    assert "!sampler || !owner || owner.Window.window === null" in cleanup
    assert 'typeof owner.scheduleResample !== "function"' in cleanup
    assert "sampler.Window.window !== null" in cleanup
    assert "sampler.unloadImage(" in cleanup
    assert 'sampler.sampleSource = "";' in cleanup
    assert "owner.iconGrabResult = null;" in cleanup
    assert "owner.scheduleResample();" in cleanup

print("AppControl icon grab teardown contracts: PASS")
