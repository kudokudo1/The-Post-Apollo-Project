#!/usr/bin/env bash
set -euo pipefail
# No real Quickshell processes or Finance owner modules exist in this fixture.
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
d=$(mktemp -d)
trap 'rm -rf -- "$d"' EXIT
mkdir -p "$d/widgets/cpuplus" "$d/services/finance" "$d/services/input" "$d/imports/Quickshell/Io" "$d/tests" "$d/runtime"
chmod 700 "$d/runtime"
cp -a "$root/components" "$d/components"
cp -a "$root/assets" "$d/assets"
cp "$root"/widgets/Finance*.js "$d/widgets/"
cp "$root"/widgets/{FinanceBankingManualStorageControls,FinanceHouseholdTimelinePane}.qml "$d/widgets/"
cp "$root"/widgets/cpuplus/{CpuPlusZramPolicyPane.qml,CpuPlusZramPolicy.js,CpuPlusAdvancedPolicyPane.qml,CpuPlusAdvancedPolicy.js,TabletCalibrationSurface.qml,CpuPlusDiagnosticExecutionButton.qml} "$d/widgets/cpuplus/"
cp "$root/services/input/TabletCalibrationPolicy.js" "$d/services/input/"
cp "$root/tests/components/tst_reset_guarded_native.qml" "$d/tests/"
cat > "$d/imports/Quickshell/Io/qmldir" <<'STUB'
module Quickshell.Io
Process 1.0 Process.qml
StdioCollector 1.0 StdioCollector.qml
STUB
cat > "$d/imports/Quickshell/Io/Process.qml" <<'STUB'
import QtQuick
QtObject {
    property bool running:false
    property var command
    property var stdout
    signal exited(int code,int exitStatus)
    onRunningChanged:if(running)throw Error("UNEXPECTED HOST PROCESS")
}
STUB
cat > "$d/imports/Quickshell/Io/StdioCollector.qml" <<'STUB'
import QtQuick
QtObject { property string text:""; signal streamFinished() }
STUB
cat > "$d/services/finance/FinanceBankingManualStore.qml" <<'STUB'
import QtQuick
QtObject {
    objectName:"fixtureBankingStore"
    property bool monitoring:false
    property string state:"failed"
    property string message:"SYNTHETIC FAILURE"
    property bool savedOnDisk:false
    property int revision:0
    property var savedSession:({mode:"empty"})
    property int refreshCalls:0
    property int saveCalls:0
    property int clearCalls:0
    signal sessionLoaded()
    signal sessionSaved()
    signal sessionCleared()
    signal storeUnavailable()
    function refresh(){refreshCalls++}
    function saveManual(value){saveCalls++;return false}
    function clearSaved(){clearCalls++;return false}
}
STUB
cat > "$d/services/finance/FinanceHouseholdReservePreferenceStore.qml" <<'STUB'
import QtQuick
QtObject {
    objectName:"fixturePreferenceStore"
    property string contextId:""
    property bool monitoring:false
    property string state:"ready"
    property string message:"SYNTHETIC"
    property bool savedOnDisk:true
    property int marginPercent:125
    property int resetCalls:0
    property int saveCalls:0
    signal preferenceLoaded()
    signal preferenceSaved()
    signal preferenceReset()
    signal preferenceUnavailable()
    function reset(){resetCalls++;marginPercent=100;preferenceReset();return true}
    function save(percent){saveCalls++;return false}
    function refresh(){}
}
STUB
export HOME="$d" XDG_CONFIG_HOME="$d/config" XDG_DATA_HOME="$d/data" XDG_RUNTIME_DIR="$d/runtime"
export DBUS_SYSTEM_BUS_ADDRESS="unix:path=$d/no-system" DBUS_SESSION_BUS_ADDRESS="unix:path=$d/no-session"
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
unset DISPLAY WAYLAND_DISPLAY SWAYSOCK
runner=/usr/lib64/qt6/bin/qmltestrunner
[[ -x "$runner" ]] || runner=$(find /usr -name qmltestrunner -type f -print -quit 2>/dev/null || true)
[[ -x "$runner" ]]
"$runner" -import "$d/imports" -input "$d/tests/tst_reset_guarded_native.qml"
