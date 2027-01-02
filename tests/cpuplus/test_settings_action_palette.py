#!/usr/bin/env python3
import re
from pathlib import Path
root = Path(__file__).resolve().parents[2]
expected = {"ConnectionsDetailsPane":[["CHECK KEYRING","yellow",2],["INSPECT LOCAL HOST","yellow"],["RELOAD SOCIAL","yellow"],["RECHECK SESSION","yellow"]],"ConnectionsOverviewPane":[["RELOAD SOCIAL STATUS","yellow"]],"KeyboardPane":[["SAMPLE LED ONCE","magenta"],["REFRESH CONFIG STATUS","magenta"],["COPY FRESH LED VALUES","magenta"],["PREPARE STARTUP RULES","green"]],"MouseScrollPane":[["STAGE SAVED PROFILE","green"],["PREPARE LIVE SCROLL","yellow"],["REFRESH SWAY INPUTS","yellow"]]}
for pane, cases in expected.items():
    source = (root / f"widgets/cpuplus/CpuPlusSettings{pane}.qml").read_text()
    for case in cases:
        label, color, *count = case
        action = r'"' + re.escape(label) + r'"[^\n]*\n[ \t]*labelPixelSize:[^\n]*\n[ \t]*accentColor: Colors\.' + color + r'$'
        assert len(re.findall(action, source, re.M)) == (count[0] if count else 1), label
assert re.search(r'"SETUP / DETAILS"[^\n]*\n[ \t]*labelPixelSize:[^\n]*\n[ \t]*accentColor: Colors\.orange', (root / "widgets/cpuplus/CpuPlusSettingsConnectionsDetailsPane.qml").read_text())
assert re.search(r'OpenButton\s*\{[^}]*label: "TELEGRAM"[^}]*actionCaption: "OPEN TELEGRAM"[^}]*onClicked: details\.telegramOpenRequested\(\)', (root / "widgets/cpuplus/CpuPlusSettingsConnectionsDetailsPane.qml").read_text())
assert 'accentColor: Colors.orange' in (root / "components/OpenButton.qml").read_text()
print("CPU++ Settings connections, keyboard and mouse action palette PASS")
