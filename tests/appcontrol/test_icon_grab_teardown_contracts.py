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

assert "selectorIconColorSampler.Window.window !== null" in text
assert "selectedIconColorSampler.Window.window !== null" in text

print("AppControl icon grab teardown contracts: PASS")
