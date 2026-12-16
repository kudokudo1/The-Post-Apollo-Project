#!/usr/bin/env python3
"""Guard against content-sized offscreen output textures."""
from pathlib import Path
source=(Path(__file__).resolve().parents[2]/"widgets/GitW.qml").read_text()
a=source.index("id: localOutputText")
b=source.index("\n                                }",a)
text=source[a:b]
assert "layer.enabled: false" in text
assert "layer.effect:" not in text
assert "gitService.actionOutput" in text
assert "gitOutputPanel.normalGitOutput(" in text
assert "wrapMode: Text.WrapAnywhere" in text
assert "contentHeight: Math.max(height, localOutputText.implicitHeight)" in source
assert "clip: true" in source[source.index("id: syntagmaPane2"):a]
print("GitW output texture guard PASS")
