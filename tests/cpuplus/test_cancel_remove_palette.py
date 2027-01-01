#!/usr/bin/env python3
from pathlib import Path
root = Path(__file__).resolve().parents[2] / "widgets/cpuplus"
ids = (root / "CpuPlusIdManagementPane.qml").read_text()
places = (root / "CpuPlusSavedPlacesPanel.qml").read_text()
cancel = ids.split('label: "CANCEL REMOVAL"', 1)[1].split('onClicked: pane.cancelRemove()', 1)[0]
assert "destructive: false" in cancel and "accentColor: Colors.red" in cancel
assert "CancelButton { keyboardActivationSignal:" in ids
assert 'interactive: pane.pendingRemoveId === ""' in cancel
create = ids.split('label: pane.creatingId ? "CANCEL NEW ID" : "+ NEW ID"', 1)[1].split("newIdNameField.text", 1)[0]
assert "destructive: false" in create
assert "accentColor: cancelActive ? Colors.red : Colors.magenta" in create
assert "pane.creatingId = !pane.creatingId;" in create
remove = places.split("ActionButton {\n                            id: removeButton", 1)[1]
assert "destructive: true" in remove and "accentColor: Colors.red" in remove
assert "available: savedPanel.canRemove" in remove and "acceptedButtons: Qt.LeftButton" in remove
assert remove.index("savedPanel.confirmRemoveId !== id") < remove.index("savedPanel.registry.removeSavedPlace(id)")
print("CPU++ cancel & remove apply common red action style without changing gates")
