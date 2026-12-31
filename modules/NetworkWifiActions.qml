import QtQuick
import Quickshell
import Quickshell.Networking as NM

// Local physical Wi-Fi bearer adapter. No route grants, identity authority,
// profile editor subprocess or credential store is created here. The observed
// Quickshell/NetworkManager object itself remains the mutation/readback owner.
Scope {
    id:owner
    required property var backend
    property var device:null
    property var networks:[]
    property bool contextActive:false
    readonly property bool radioEnabled:backend?.wifiEnabled===true
    readonly property bool hardwareEnabled:backend?.wifiHardwareEnabled===true
    readonly property bool radioPending:typeof radioExpected==="boolean"
    readonly property bool radioAvailable:contextActive&&hardwareEnabled&&!radioPending&&phase==="idle"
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
        return !!network&&!!device&&networks&&typeof networks.includes==="function"&&networks.includes(network)
            &&network.device===device;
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
        return contextActive&&radioEnabled&&!radioPending&&!busy&&validTarget(network)
            &&network.stateChanging!==true
            &&(network.connected===true?typeof network.disconnect==="function":
                 typeof network.connect==="function"&&(network.known===true||openNetwork(network)
                     ||(personal(network)&&typeof network.connectWithPsk==="function")));
    }
    function finish(message) {
        actionDeadline.stop();
        phase="idle";pendingTarget=null;pendingDevice=null;
        status=message;
    }
    function settleObserved() {
        const network=pendingTarget;
        if(!network)return;
        if(!validTarget(network)||pendingDevice!==device){
            finish("NETWORK NO LONGER OBSERVED // RESULT UNVERIFIED");return;
        }
        if(phase==="disconnecting"&&network.connected===false){
            finish("DISCONNECTED // DEVICE READBACK");return;
        }
        if((phase==="connecting"||phase==="password")&&network.connected===true){
            finish(network.known===true?"CONNECTED // SAVED PROFILE OBSERVED":"CONNECTED // DEVICE READBACK");return;
        }
    }
    function request(network) {
        if(!canRequest(network))return false;
        pendingDevice=device;pendingTarget=network;
        const disconnecting=network.connected===true;
        phase=disconnecting?"disconnecting":"connecting";
        status="REQUESTED // WAITING FOR DEVICE STATE";
        actionDeadline.restart();
        try {
            // Prefer native connect without a secret. The backend may
            // already have credentials, including a saved profile.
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
        // No property, console, process arguments, files, or clipboard copy.
        // This lexical value is handed only to the native NM adapter.
        phase="connecting";status="REQUESTED // WAITING FOR DEVICE STATE";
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
        if(reason===NM.ConnectionFailReason.NoSecrets&&phase==="connecting"
                &&contextActive&&radioEnabled&&validTarget(pendingTarget)&&pendingDevice===device
                &&personal(pendingTarget)&&typeof pendingTarget.connectWithPsk==="function"){
            actionDeadline.stop();phase="password";status="PASSWORD REQUIRED OR REJECTED";return;
        }
        finish(reason===NM.ConnectionFailReason.NoSecrets?
            "CREDENTIALS REQUIRED // UNSUPPORTED PROFILE USES EDITOR":
            "CONNECTION FAILED // DEVICE REPORTED FAILURE");
    }

    function requestRadio(on) {
        if(!radioAvailable||typeof on!=="boolean"||on===radioEnabled)return false;
        if(!on)stopScan("");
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
        if(observed&&owned)try{observed.scannerEnabled=false;}catch(_){}
        if(message)scanNotice=message;
    }
    onRadioEnabledChanged:{
        settleRadio();
        if(!radioEnabled){stopScan("");scanNotice="";if(pendingTarget)finish("RADIO OFF // CONNECTION NOT VERIFIED");}
    }
    onContextActiveChanged:if(!contextActive){stopScan("");scanNotice="";if(needsPassword)cancelPassword();}
    onDeviceChanged:{
        if(scanDevice&&scanDevice!==device)stopScan("SCAN TARGET CHANGED");
        if(pendingTarget&&pendingDevice!==device)finish("NETWORK TARGET CHANGED // RESULT UNVERIFIED");
    }
    onNetworksChanged:if(pendingTarget&&!validTarget(pendingTarget))finish("NETWORK NO LONGER OBSERVED // RESULT UNVERIFIED")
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
