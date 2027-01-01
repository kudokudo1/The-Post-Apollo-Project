#!/usr/bin/env python3
"""Exact production output owner and cold-chassis fixture extraction."""
from pathlib import Path
import re,sys
ROOT=Path(__file__).resolve().parents[2]
source=(ROOT/'shell.qml').read_text()
assert 'screen: Quickshell.screens.find(s => s.name === "DP-5")' not in source
for owner in ('hospitalWindow','gitWindow','weatherStationWindow','timewWindow','notificationsHubWindow','messagingWindow'):
    # All are single shell declarations; verify the owner before its next major declaration.
    pos=source.index('id: '+owner+'\n')
    chunk=source[pos:pos+2300]
    assert re.search(r'screen:\s*shellRoot.bottomDockOutput\s*visible:\s*shellRoot.bottomDockMayMap',chunk), owner
assert 'visible: shellRoot.bottomDockMayMap && NotificationsService.activeNotifications.count > 0' in source
assert 'target: timeResyncAuthLoader.active ? timeResyncAuthLoader.item : null' in source
assert 'visible: !!ownerOutput && authAgent.isActive' in (ROOT/'widgets/TimeResyncAuthW.qml').read_text()
store=(ROOT/'components/ShellDisplaySettings.qml').read_text()
assert 'DisplayPolicy.resolve(outputs, state.appliedOutputName)' in store
assert 'state.appliedOutputName = initialCandidate.name' in store
saved=store.split('onSaved:',1)[1].split('onSaveFailed:',1)[0]
assert 'state.name = state.pending' in saved and 'state.applied' not in saved
assert 'SAVED // APPLIES NEXT SHELL RELOAD' in store
assert 'visible: preferredShellOutput !== null' in source
# Exact shared owner, no substitute gate logic in test.
start=source.index('    readonly property var preferredShellOutput:')
end=source.index('    // Do not compile the startup witness',start)
gate=source[start:end]
start=source.index('    onBottomDockOutputChanged:')
end=source.index('\n    anchors {',start)
gate+=source[start:end]+'\n    readonly property var shellDisplayOwner: shellDisplayPreferences\n'
start=source.index('            PanelWindow {\n                id: gitColdChassis')
end=source.index('            // Built on first open',start)
cold=source[start:end]
assert 'visible: shellRoot.bottomDockMayMap && gitHost.menuOpen' in cold and 'screen: shellRoot.bottomDockOutput' in cold and 'firstOpenControlsFrame' in cold
if len(sys.argv)>1:
    fixture=(ROOT/'tests/fixtures/ShellPreferredOutputNative.qml').read_text()
    assert fixture.count('// SHELL_OUTPUT_GATE')==fixture.count('// SHELL_GIT_COLD_CHASSIS')==1
    Path(sys.argv[1]).write_text(fixture.replace('// SHELL_OUTPUT_GATE',gate).replace('// SHELL_GIT_COLD_CHASSIS',cold))
print('SHELL_PREFERRED_OUTPUT_SOURCE_PASS real shell owners, readiness gate, cold chassis and deferred authorization output')
