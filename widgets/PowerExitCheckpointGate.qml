import QtQuick

// One explicit confirmed exit intent. The native checkpoint helper never
// exits the computer. Late success after cancellation cannot trigger exit.
QtObject {
    id:gate
    property string intent:""
    property string phase:"idle"
    property bool busy:false
    property var startCheck:null
    signal exitRequested(string action)

    function request(action) {
        if (busy || phase!=="idle" || !["logout","reboot","shutdown"].includes(action)) return false;
        intent=action;phase="checking";busy=true;
        if(startCheck?.()!==true) {busy=false;phase="failed";}
        return true;
    }
    function complete(code,normalExit) {
        if (!busy) return false;
        busy=false;
        if (phase!=="checking" || !intent) {intent="";phase="idle";return false;}
        if (normalExit===true && (code===0 || code===10)) return commit();
        phase="failed";return false;
    }
    function commit() {
        const exact=intent;
        if (!["logout","reboot","shutdown"].includes(exact)) return false;
        intent="";phase="idle";
        exitRequested(exact);
        return true;
    }
    function retry() {
        if (busy || phase!=="failed" || !intent) return false;
        const exact=intent;
        phase="idle";intent="";
        return request(exact);
    }
    function continueWithoutSave() {
        return !busy && phase==="failed" && commit();
    }
    function cancel() {
        const active=phase!=="idle";
        intent="";phase="idle";
        return active;
    }
}
