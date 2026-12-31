import QtQuick
import Quickshell
import Quickshell.Networking as NM
import Quickshell.Io

// Local physical Wi-Fi bearer adapter. No route grants, identity authority,
// profile editor subprocess or credential store is created here. The observed
// Quickshell/NetworkManager object itself remains the mutation/readback owner.
Scope {
    id:owner
    required property var backend
    property var device:null
    property var networks:[]
    property bool contextActive:false
    // Production enables this; isolated fixtures may inject a synthetic
    // explicit result. Only the SSID observation is sent, never credentials.
    property bool requireProfileAdmission:false
    property var admissionTransport:null
    property int admissionEpoch:-1
    property bool admissionOutputSeen:false
    property bool admissionExitSeen:false
    property bool admissionExitOk:false
    property string admissionReply:""
    property var admissionContinuation:null
    function admissionPending(){return phase==="admission"||phase==="admission-password";}
    function beginAdmission(network,continuation=null){
        if(admissionWorker.running)return false;
        pendingDevice=device;pendingTarget=network;admissionContinuation=continuation;phase=continuation?"admission-password":"admission";dispatchKind="";
        admissionEpoch=intentEpoch;admissionOutputSeen=false;admissionExitSeen=false;admissionExitOk=false;admissionReply="";
        status="CHECKING SAVED PROFILE TRASH...";
        actionDeadline.restart();
        const request={action:"check-wifi",ssid:String(network.name??"")},epoch=admissionEpoch;
        if(admissionTransport)admissionTransport.submit(request,result=>owner.finishAdmission(result,epoch));
        else admissionWorker.running=true;
        return true;
    }
    function finishAdmission(result,epoch){
        if(!admissionPending()||epoch!==admissionEpoch||epoch!==intentEpoch)return;
        const network=pendingTarget;
        if(!contextActive||!radioEnabled||pendingDevice!==device||!validTarget(network)){finish("NETWORK NO LONGER OBSERVED // CHOOSE AGAIN");return;}
        if(result?.ok!==true){finish(result?.notice??"PROFILE ADMISSION UNAVAILABLE // REFRESH");return;}
        actionDeadline.stop();
        const next=admissionContinuation;admissionContinuation=null;
        if(next){phase="password";next();}
        else dispatchStart(network);
    }
    function settleAdmission(){
        if(!admissionExitSeen||!admissionOutputSeen)return;
        let result=null;try{result=JSON.parse(admissionReply)}catch(_){}
        finishAdmission(admissionExitOk?result:null,admissionEpoch);
    }
    Process{
        id:admissionWorker
        command:["/usr/bin/python3","-B",Quickshell.shellPath("scripts/network/wifi_profiles.py")]
        stdinEnabled:true
        onStarted:if(owner.admissionPending())write(JSON.stringify({action:"check-wifi",ssid:String(owner.pendingTarget?.name??"")})+"\n")
        stdout:StdioCollector{onStreamFinished:{owner.admissionReply=text;owner.admissionOutputSeen=true;owner.settleAdmission()}}
        onExited:(code,status)=>{owner.admissionExitSeen=true;owner.admissionExitOk=code===0&&status===0;owner.settleAdmission()}
    }
    // Native objects cease being listed when scanning stops; keep only a bounded
    // in-memory observation record, never a secret or a name-based action target.
    property var displayRows:[]
    property var cacheDevice:null
    property bool retentionBoundary:false
    property bool observedScannerEnabled:false
    function noteScannerChange(){
        const on=device?.scannerEnabled===true;
        if(!on&&observedScannerEnabled){retentionBoundary=true;Qt.callLater(()=>retentionBoundary=false);}
        observedScannerEnabled=on;refreshRows();
    }
    property int intentEpoch:0
    property var queuedTarget:null
    property int queuedEpoch:-1
    property string dispatchKind:""
    function refreshRows(){
        if(!radioEnabled||!device){displayRows=[];cacheDevice=device;return;}
        if(cacheDevice!==device){displayRows=[];cacheDevice=device;observedScannerEnabled=device.scannerEnabled===true;}
        const current=(networks??[]).filter(n=>n&&n.device===device);
        const activeScan=device.scannerEnabled===true;
        const old=displayRows;
        const next=current.slice(0,128).map(n=>({native:n,name:String(n.name??"").slice(0,256),security:n.security,signalStrength:n.signalStrength,known:n.known===true,retained:false,actionRetained:false}));
        for(const r of old){
            if(next.length>=128)break;
            if(current.includes(r.native)||next.some(n=>n.name===r.name&&n.security===r.security))continue;
            next.push({native:r.native,name:r.name,security:r.security,signalStrength:r.signalStrength,known:r.known,retained:true,
                actionRetained:!activeScan&&!!r.native&&!r.known&&(r.actionRetained||(!r.retained&&(retentionBoundary||observedScannerEnabled)))});
        }
        // Keep stable native row order even when unknown APs are hidden by
        // scanner stop, so an inline credential editor does not jump rows.
        const ordered=[];
        for(const r of old){const match=next.find(n=>n.native&&n.native===r.native)||next.find(n=>n.name===r.name&&n.security===r.security&&!ordered.includes(n));if(match&&!ordered.includes(match))ordered.push(match);}
        for(const n of next)if(!ordered.includes(n))ordered.push(n);
        displayRows=ordered.filter(n=>!n.retained).concat(ordered.filter(n=>n.retained));
    }
    function rowTarget(row){return row?.native&&validTarget(row.native)?row.native:null;}
    function isCachedLive(network){return !!network&&device?.scannerEnabled!==true&&displayRows.some(r=>r.native===network&&r.actionRetained===true);}
    Component.onCompleted:refreshRows()
    readonly property bool radioEnabled:backend?.wifiEnabled===true
    readonly property bool hardwareEnabled:backend?.wifiHardwareEnabled===true
    readonly property bool radioPending:typeof radioExpected==="boolean"
    readonly property bool radioAvailable:contextActive&&hardwareEnabled&&!radioPending
        &&typeof backend?.wifiEnabled==="boolean"
    property var radioExpected:null
    property string radioNotice:""

    property var scanDevice:null
    property bool scanOwned:false
    property bool scanConfirmed:false
    readonly property bool scanActive:scanDevice!==null
    readonly property bool scanAvailable:contextActive&&radioEnabled&&!radioPending&&!!device
        &&typeof device.scannerEnabled==="boolean"
    property string scanNotice:""

    property var pendingTarget:null
    property var pendingDevice:null
    property string phase:"idle" // connecting | disconnecting | password
    readonly property bool needsPassword:phase==="password"&&pendingTarget!==null
    readonly property bool busy:phase!=="idle"
    property string status:""

    // Exactly the current observed object on the chosen physical interface,
    // not a string/SSID lookup. Duplicate names cannot select a stale target.
    function validTarget(network) {
        return !!network&&!!device&&network.device===device&&(networks?.includes(network)||isCachedLive(network));
    }
    function personal(network) {
        const s=network?.security;
        return s===NM.WifiSecurityType.WpaPsk||s===NM.WifiSecurityType.Wpa2Psk||s===NM.WifiSecurityType.Sae;
    }
    function openNetwork(network) {
        return network?.security===NM.WifiSecurityType.Open||network?.security===NM.WifiSecurityType.Owe;
    }
    function securityLabel(network) {
        const s=network?.security;
        if(s===NM.WifiSecurityType.Open)return "OPEN";
        if(s===NM.WifiSecurityType.Owe)return "OWE";
        if(s===NM.WifiSecurityType.Sae)return "WPA3 PERSONAL";
        if(s===NM.WifiSecurityType.Wpa2Psk)return "WPA2 PERSONAL";
        if(s===NM.WifiSecurityType.WpaPsk)return "WPA PERSONAL";
        if(s===NM.WifiSecurityType.Wpa3SuiteB192||s===NM.WifiSecurityType.Wpa2Eap||s===NM.WifiSecurityType.WpaEap)
            return "ENTERPRISE";
        if(s===NM.WifiSecurityType.StaticWep||s===NM.WifiSecurityType.DynamicWep||s===NM.WifiSecurityType.Leap)
            return "LEGACY SECURITY";
        return "SECURITY UNKNOWN";
    }
    function canRequest(network) {
        return contextActive&&radioEnabled&&!radioPending&&validTarget(network)&&network!==pendingTarget
            &&network.stateChanging!==true
            &&(network.connected===true?typeof network.disconnect==="function":
                 typeof network.connect==="function"&&(network.known===true||openNetwork(network)
                     ||(personal(network)&&typeof network.connectWithPsk==="function")));
    }
    function finish(message,verified=false) {
        actionDeadline.stop();
        const queued=queuedTarget,epoch=queuedEpoch;
        queuedTarget=null;queuedEpoch=-1;
        admissionContinuation=null;const checking=admissionPending();phase="idle";pendingTarget=null;pendingDevice=null;dispatchKind="";if(checking&&admissionWorker.running)admissionWorker.running=false;
        status=message;
        if(queued&&verified&&epoch===intentEpoch)Qt.callLater(()=>{
            if(epoch===intentEpoch&&contextActive){if(!validTarget(queued)||!start(queued))status="QUEUED NETWORK NO LONGER READY // CHOOSE AGAIN";}
        });
        else if(queued&&!verified)status+=" // CHOOSE NETWORK AGAIN";
    }
    function settleObserved() {
        const network=pendingTarget;
        if(!network)return;
        if(!validTarget(network)||pendingDevice!==device){
            finish("NETWORK NO LONGER OBSERVED // RESULT UNVERIFIED");return;
        }
        if(phase==="disconnecting"&&network.connected===false){
            finish("DISCONNECTED // DEVICE READBACK",true);return;
        }
        if((phase==="connecting"||phase==="password")&&network.connected===true){
            finish(network.known===true?"CONNECTED // SAVED PROFILE OBSERVED":"CONNECTED // DEVICE READBACK",true);return;
        }
    }
    function request(network) {
        if(!canRequest(network)||admissionPending())return false;
        intentEpoch++;
        // Updating an existing profile PSK is an asynchronous write followed
        // by activation in Quickshell; do not race another activation with it.
        // Accept the latest different row immediately and dispatch once that
        // native operation settles, never retaining a queued password.
        if(dispatchKind==="profile-psk"){
            queuedTarget=network;queuedEpoch=intentEpoch;
            status="SWITCH QUEUED // WAITING FOR PROFILE UPDATE";return true;
        }
        if(pendingTarget)finish("SWITCH SUPERSEDED");
        return start(network);
    }
    function start(network){
        if(!contextActive||!radioEnabled||!validTarget(network)||network.stateChanging===true)return false;
        if(requireProfileAdmission&&network.connected!==true)return beginAdmission(network);
        return dispatchStart(network);
    }
    function dispatchStart(network){
        if(!contextActive||!radioEnabled||!validTarget(network)||network.stateChanging===true){finish("NETWORK NO LONGER READY // CHOOSE AGAIN");return false;}
        pendingDevice=device;pendingTarget=network;
        const disconnecting=network.connected===true;
        // Unknown secured networks must never start a native activation before
        // the user explicitly supplies credentials; existing link stays up.
        if(!disconnecting&&network.known!==true&&personal(network)){
            phase="password";dispatchKind="";status="PASSWORD REQUIRED // NOT CONNECTING";return true;
        }
        phase=disconnecting?"disconnecting":"connecting";dispatchKind=phase;
        status="REQUESTED // WAITING FOR DEVICE STATE";
        actionDeadline.restart();
        try {
            if(disconnecting)network.disconnect();
            else network.connect();
        }catch(_){finish("CONNECTION REQUEST REFUSED");return false;}
        settleObserved();
        return true;
    }
    function validPassword(value) {
        if(!needsPassword||typeof value!=="string"||!personal(pendingTarget)||!validTarget(pendingTarget)
            ||pendingTarget.stateChanging===true||!value.length||value.length>256)return false;
        if(pendingTarget.security===NM.WifiSecurityType.Sae)
            return !/[\u0000\r\n]/.test(value); // SAE differs from WPA-PSK.
        return /^[\x20-\x7e]{8,63}$/.test(value)||/^[a-fA-F0-9]{64}$/.test(value);
    }
    function submitPassword(value) {
        const network=pendingTarget;
        if(!contextActive||!radioEnabled||!validPassword(value)||pendingDevice!==device
                ||typeof network?.connectWithPsk!=="function")return false;
        // Second check: a profile may have gone to Trash while the
        // password entry was open. The submitted value exists only in this
        // bounded lexical continuation (cleared on every outcome); never
        // in the helper request, stdout, files, clipboard or a string property.
        if(requireProfileAdmission)return beginAdmission(network,()=>owner.dispatchPassword(value));
        return dispatchPassword(value);
    }
    function dispatchPassword(value){
        const network=pendingTarget;
        if(!contextActive||!radioEnabled||!validPassword(value)||pendingDevice!==device||typeof network?.connectWithPsk!=="function"){finish("PASSWORD REQUEST NO LONGER READY");return false;}
        // Hand the lexical value only to the native NM adapter.
        phase="connecting";dispatchKind=network.known===true?"profile-psk":"activation-psk";status="REQUESTED // WAITING FOR DEVICE STATE";
        actionDeadline.restart();
        try {network.connectWithPsk(value);}
        catch(_){finish("CONNECTION REQUEST REFUSED");return false;}
        settleObserved();
        return true;
    }
    function cancelPassword() {
        if(!needsPassword)return false;
        finish("PASSWORD ENTRY CANCELED");return true;
    }
    function failed(reason) {
        if(!pendingTarget)return;
        if(queuedTarget){finish("PREVIOUS CONNECTION FAILED // SWITCHING",true);return;}
        if(reason===NM.ConnectionFailReason.NoSecrets&&phase==="connecting"
                &&contextActive&&radioEnabled&&validTarget(pendingTarget)&&pendingDevice===device
                &&personal(pendingTarget)&&typeof pendingTarget.connectWithPsk==="function"){
            actionDeadline.stop();phase="password";dispatchKind="";status="PASSWORD REQUIRED OR REJECTED";return;
        }
        finish(reason===NM.ConnectionFailReason.NoSecrets?
            "CREDENTIALS REQUIRED // UNSUPPORTED PROFILE USES EDITOR":
            "CONNECTION FAILED // DEVICE REPORTED FAILURE");
    }

    function requestRadio(on) {
        if(!radioAvailable||typeof on!=="boolean"||on===radioEnabled)return false;
        if(!on){stopScan("");queuedTarget=null;queuedEpoch=-1;intentEpoch++;}
        radioExpected=on;radioNotice="RADIO CHANGE REQUESTED // VERIFYING";
        radioDeadline.restart();
        try{backend.wifiEnabled=on;}
        catch(_){radioDeadline.stop();radioExpected=null;radioNotice="RADIO CHANGE REFUSED";return false;}
        settleRadio();return true;
    }
    function settleRadio(){
        if(radioPending&&radioEnabled===radioExpected){
            radioDeadline.stop();radioExpected=null;
            radioNotice=radioEnabled?"WI-FI ENABLED // DEVICE READBACK":"WI-FI DISABLED // DEVICE READBACK";
        }
    }
    function requestScan() {
        if(!scanAvailable||scanActive)return false;
        if(device.scannerEnabled===true){
            scanNotice="SCANNER ALREADY ACTIVE // OBSERVING";return true;
        }
        scanDevice=device;scanOwned=true;scanConfirmed=false;
        scanNotice="SCAN REQUESTED // VERIFYING";scanDeadline.restart();
        try{scanDevice.scannerEnabled=true;}
        catch(_){stopScan("SCAN REQUEST REFUSED");return false;}
        if(scanDevice?.scannerEnabled===true){scanConfirmed=true;scanNotice="SCAN ACTIVE // OBSERVING NETWORKS";}
        return true;
    }
    function stopScan(message=scanConfirmed?"SCAN WINDOW ENDED // OBSERVATIONS RETAINED":"SCAN STOPPED // NOT CONFIRMED") {
        const observed=scanDevice,owned=scanOwned;
        scanDeadline.stop();scanOwned=false;scanDevice=null;scanConfirmed=false;
        // Never switch another device's scanner off, nor a scanner which
        // was already active before this explicit bounded request.
        if(observed&&owned)try{retentionBoundary=true;observed.scannerEnabled=false;Qt.callLater(()=>retentionBoundary=false);}catch(_){}
        if(message)scanNotice=message;
    }
    onRadioEnabledChanged:{
        refreshRows();settleRadio();
        if(!radioEnabled){stopScan("");scanNotice="";if(pendingTarget)finish("RADIO OFF // CONNECTION NOT VERIFIED");}
    }
    onContextActiveChanged:if(!contextActive){intentEpoch++;queuedTarget=null;queuedEpoch=-1;stopScan("");scanNotice="";if(needsPassword)cancelPassword();else if(admissionPending()){finish("PROFILE ADMISSION CANCELED");}}
    onDeviceChanged:{
        refreshRows();
        if(scanDevice&&scanDevice!==device)stopScan("SCAN TARGET CHANGED");
        if(pendingTarget&&pendingDevice!==device)finish("NETWORK TARGET CHANGED // RESULT UNVERIFIED");
    }
    onNetworksChanged:{refreshRows();if(pendingTarget&&!validTarget(pendingTarget))finish("NETWORK NO LONGER OBSERVED // RESULT UNVERIFIED");}
    onPendingTargetChanged:if(!pendingTarget&&phase!=="idle")finish("NETWORK OBJECT RETIRED // RESULT UNVERIFIED")
    onScanDeviceChanged:if(!scanDevice&&scanOwned){scanDeadline.stop();scanOwned=false;scanConfirmed=false;scanNotice="SCAN TARGET RETIRED";}
    Component.onDestruction:stopScan("")

    Timer{id:actionDeadline;interval:30000;repeat:false;onTriggered:owner.finish("CONNECTION RESULT NOT VERIFIED // NO AUTOMATIC RETRY")}
    Timer{id:scanDeadline;interval:12000;repeat:false;onTriggered:owner.stopScan()}
    Timer{id:radioDeadline;interval:8000;repeat:false;onTriggered:{owner.radioExpected=null;owner.radioNotice="RADIO RESULT NOT VERIFIED";}}
    Connections{
        target:owner.device
        ignoreUnknownSignals:true
        function onScannerEnabledChanged(){
            owner.noteScannerChange();
            if(!owner.scanActive&&owner.scanNotice==="SCANNER ALREADY ACTIVE // OBSERVING"&&owner.device?.scannerEnabled!==true)
                owner.scanNotice="SCANNER STOPPED // DEVICE READBACK";
        }
    }
    Connections{
        target:owner.scanDevice
        ignoreUnknownSignals:true
        function onScannerEnabledChanged(){
            if(owner.scanDevice?.scannerEnabled===true){
                owner.scanConfirmed=true;owner.scanNotice="SCAN ACTIVE // OBSERVING NETWORKS";
            }else if(owner.scanConfirmed)owner.stopScan("SCANNER STOPPED // DEVICE READBACK");
        }
    }
    Connections{
        target:owner.pendingTarget
        ignoreUnknownSignals:true
        function onConnectionFailed(reason){owner.failed(reason);}
        function onConnectedChanged(){owner.settleObserved();}
        function onStateChangingChanged(){owner.settleObserved();}
    }
}
