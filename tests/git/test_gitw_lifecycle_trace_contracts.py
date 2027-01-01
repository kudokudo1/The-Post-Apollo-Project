#!/usr/bin/env python3
"""Structural guards for opt-in event-only lifecycle trace."""
from pathlib import Path
root = Path(__file__).resolve().parents[2]
s = (root / "widgets/GitW.qml").read_text()
shell = (root / "shell.qml").read_text()
assert 'Quickshell.env("POST_APOLLO_GIT_LIFECYCLE_TRACE") === "1"' in s
assert 'if (!gitLifecycleTraceEnabled)' in s
assert 'wallMs=" + Date.now()' in s
for page in ("Repository","History","Blame","Changes","Operations","Branches"):
    a=s.index("                    Loader {\n                        id: git"+page+"ViewLoader")
    b=s.index("\n                    }",a)
    block=s[a:b]
    for event in ("construct-enter","construct-return","loader-loaded","restore-return","retire-enter","retire-return"):
        assert 'root.traceGitLifecycle("'+page.lower()+'", "'+event+'"' in block,(page,event)
    assert block.index('"construct-enter"') < block.index("active = true;") < block.index('"construct-return"')
    assert block.index('"retire-enter"') < block.index(".active = false;") < block.index('"retire-return"')
    assert block.count("Timer {")==1
    assert block.count("root.gitLifecycleTraceEnabled === true")==6
for event in ("open-handler-enter","open-handler-return","close-handler-enter","close-handler-return"):
    assert '"'+event+'"' in s
# Incubation, a logical menu-open flag and a submitted controls frame
# are distinct. Keep the cover until the last one; never make the map
# or Git data readiness a prerequisite for releasing the cover.
preview = shell.split("id: gitColdChassis", 1)[1].split("id: gitHost", 1)[0]
assert "visible: gitHost.menuOpen" in preview
assert "(!builtWindow || !builtWindow.firstOpenControlsFrame)" in preview
assert "gitHost.built" not in preview
assert "mask: Region { item: coldClose }" in preview
assert preview.count("gitHost.close()") == 2  # physical Close and Escape
first_frame = s.split("property bool firstOpenControlsFrame: false", 1)[1].split(
    "readonly property bool gitLifecycleTraceEnabled", 1)[0]
assert "root.contentItem.Window.window" in first_frame
assert "function onFrameSwapped()" in first_frame
assert "if (root.firstOpenControlsFrame || !root.menuOpen || !root.visiblePageControlsReady)" in first_frame
assert first_frame.count("root.firstOpenControlsFrame = true") == 1
assert "controlMap" not in first_frame and "openContentReady" not in first_frame
print("GitW lifecycle trace source guards PASS")
