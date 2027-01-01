#!/usr/bin/env python3
"""Archive storage-domain color is explicit, not a new operation or global theme."""
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[2]
def text(name):
    return (ROOT / name).read_text(encoding='utf-8')

trash = text('modules/Trash.qml')
assert re.search(r'accentColor: modelData === "BURN"\s*\? Colors.red : modelData === "ARCHIVE" \? Colors.blue : Colors.cyan', trash)
for heading in ('ARCHIVE // ', 'ARCHIVE // CAPACITY'):
    assert re.search(r'color: Colors.blue[^}]*text: "' + re.escape(heading), trash)
assert re.search(r'label: "SAVE COPY"\s*labelPixelSize: 9\s*accentColor: Colors.blue', trash)
assert re.search(r'id: saveSnapshotButton[\s\S]*?\? Colors.green : Colors.blue[\s\S]*?requestSnapshot\(modelData\)', trash)
assert 'archiveCapacityRatio >= 1 ? Colors.red' in trash
assert 'archiveCapacityRatio >= 0.80 ? Colors.orange : Colors.cyan' in trash
assert 'normalDockGlowColor: Colors.green' in trash
assert re.search(r'label: "BURN COPY"\s*labelPixelSize: 9\s*accentColor: Colors.red\s*destructive: true', trash)

weather = text('widgets/weather/StationEventContextCard.qml')
assert re.search(r'label: "ARCHIVE"\s*labelPixelSize: 9\s*accentColor: Colors.blue\s*available: card.archiveAvailable\s*onClicked: card.archiveRequested\(\)', weather)
assert re.search(r'text: "ARCHIVE HISTORY // SOURCE-NATIVE SNAPSHOTS"\s*font.pixelSize: 10\s*color: Colors.blue',weather)
hospital = text('widgets/HospitalW.qml')
assert re.search(r'label: "ARCHIVE"\s*idleAccent: Colors.blue\s*selected: root.operationsSurface === "archive"\s*onTriggered: root.openArchive\(\)', hospital)
mode = hospital.split('component HospitalModeTab:',1)[1].split('component SectionLabel:',1)[0]
assert 'property color idleAccent: Colors.cyan' in mode
assert '? Colors.magenta' in mode and '? Colors.orange' in mode and '? Colors.yellow' in mode
assert re.search(r'text: "ARCHIVE // RECEPTION HISTORY"\s*font.pixelSize: 12\s*color: Colors.blue', text('widgets/HospitalArchiveView.qml'))
tray = text('widgets/messanger/IdentityCenterLocalArchiveTray.qml')
assert re.search(r'text: "ARCHIVE TRAY // "[^\n]*\n\s*color: Colors.blue', tray)
assert re.search(r'role: "refresh"\s*width: 116\s*height: 28\s*label: "RESTORE"', tray)
assert re.search(r'objectName: "orgArchiveRemoveAction"\s*role: "danger"',tray)
assert 'Blue identifies Credenza and its storage domain.' in text('widgets/CredenzaW.qml')
print('ARCHIVE_BLUE_IDENTITY_PASS: exact Archive domains/actions, unchanged states and separate recovery/destruction')
