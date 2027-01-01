pragma Singleton
import QtQuick
QtObject {
    property int requests:0
    readonly property bool aiScopeCheckBusy:false
    signal aiScopeChecked(int requestId, bool confirmed)
    function requestConsumerRefresh() { requests++; }
    function aiSelection() { requests++; return null; }
    function requestAiScopeCheck(scope) { requests++; return 0; }
}
