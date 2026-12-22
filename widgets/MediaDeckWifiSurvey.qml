import QtQuick
import Quickshell
import Quickshell.Io
import "MediaDeckWifiSurveyPolicy.js" as Survey

// A local in-memory read of NetworkManager observations. Only request()
// launches a process. This object cannot set Wi-Fi, join an AP, or grant a route.
Scope {
    id: survey
    property string preferredBand: "auto"
    property bool available: true
    readonly property bool busy: status === "reading"
    property string status: "idle"
    property bool lastRequestWasScan: false
    property var rows: []
    property var adapters: []
    property int ignoredRows: 0
    readonly property var activeRows: rows.filter(row=>row.active)
    readonly property var preference: Survey.prefer(rows,preferredBand)
    readonly property var candidate: preference.candidate
    readonly property bool candidateFallback: preference.fallback
    signal completed(string status)

    property var accessResult: null
    property var adapterResult: null
    function clear() {
        status="idle";
        deadline.stop();
        accessResult=null;
        adapterResult=null;
        rows=[];
        adapters=[];
        ignoredRows=0;
        aps.running=false;
        devices.running=false;
    }
    function request(forceScan = false) {
        // Only an explicit true from the user-operated Scan button requests
        // fresh observations. Opening/closing/tuning must not call it.
        if (busy || aps.running || devices.running) return false;
        clear();
        if (!available) {
            status="unavailable";
            completed(status);
            return false;
        }
        lastRequestWasScan=forceScan === true;
        status="reading";
        deadline.restart();
        aps.running=true;
        devices.running=true;
        return true;
    }
    function finishWhenReady() {
        if (!busy || !accessResult || !adapterResult) return;
        deadline.stop();
        const result=accessResult;
        rows=result.valid ? result.rows : [];
        ignoredRows=result.ignored;
        adapters=Survey.adaptersSeen(adapterResult.text, rows);
        status=result.valid ? (rows.length ? "ready" : "empty") : result.status;
        accessResult=null;
        adapterResult=null;
        completed(status);
    }
    onAvailableChanged: if (!available) clear()
    Timer {
        id: deadline
        interval: survey.lastRequestWasScan ? 18000 : 2600
        onTriggered: {
            survey.clear();
            survey.status="timeout";
            survey.completed(survey.status);
        }
    }
    Process {
        id: aps
        // Fixed arguments and C locale; no shell, external identifiers,
        // Wi-Fi settings mutations or profile queries; scan is explicit only.
        command: ["/usr/bin/nmcli","--colors","no","--terse","--escape","yes",
            "--fields","IN-USE,SSID-HEX,CHAN,FREQ,SIGNAL,DEVICE","device","wifi","list","--rescan",survey.lastRequestWasScan ? "yes" : "no"]
        environment: ({LC_ALL:"C",LANG:"C"})
        stdout: StdioCollector { id: apOutput }
        onExited: code => {
            if (!survey.busy) return;
            const read=code===0 ? Survey.accessPoints(apOutput.text) : {valid:false,ignored:0};
            survey.accessResult=Object.assign({},read,{status:code===0 ? "unsupported" : "unavailable"});
            survey.finishWhenReady();
        }
    }
    Process {
        id: devices
        command: ["/usr/bin/nmcli","--colors","no","--terse","--escape","yes",
            "--fields","DEVICE,TYPE,STATE","device","status"]
        environment: ({LC_ALL:"C",LANG:"C"})
        stdout: StdioCollector { id: deviceOutput }
        onExited: code => {
            if (!survey.busy) return;
            survey.adapterResult={text:code===0 ? deviceOutput.text : ""};
            survey.finishWhenReady();
        }
    }
}
