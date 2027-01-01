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
    // The explicit connect intent can plan, restore and then activate an
    // exact saved profile. Read-only planning never carries credentials; a new
    // enterprise profile uses explicit typed stdin to the existing NM owner.
    property bool requireProfileAdmission:false
    property var admissionTransport:null
    property int admissionEpoch:-1
    property int admissionSerial:0
    property bool admissionInFlight:false
    property bool admissionOutputSeen:false
    property bool admissionExitSeen:false
    property bool admissionExitOk:false
    property string admissionReply:""
    property var admissionContinuation:null
    property var admissionRequest:null
    property var admissionCandidate:null
    property bool savedCredentialChoice:false
    property bool admissionNoSecrets:false
    property bool admissionDeviceActive:false
    readonly property bool canUseSavedCredentials:needsPassword&&savedCredentialChoice
    readonly property bool canEnterPassword:needsPassword&&personal(pendingTarget)&&(!admissionCandidate||admissionCandidate.passwordEditable===true)
    property var admissionChoices:[]
    property string admissionDevicePath:""
    property var enterpriseOffer:null
    readonly property bool needsEnterprise:phase==="enterprise"&&pendingTarget!==null&&enterpriseOffer!==null
    function enterpriseSecurity(network){if(typeof network?.name!=="string"||!network.name.trim()||/[\u0000-\u001f\u007f-\u009f\u200e\u200f\u202a-\u202e\u2066-\u2069]/.test(network.name))return "";return network?.security===NM.WifiSecurityType.Wpa2Eap?"wpa2-eap":network?.security===NM.WifiSecurityType.WpaEap?"wpa-eap":"";}
    function prepareEnterprise(network){
        const security=enterpriseSecurity(network);if(!security){finish("ENTERPRISE SECURITY REQUIRES ADVANCED EDITOR");return false;}
        admissionEpoch=intentEpoch;status="CHECKING EXACT ENTERPRISE ACCESS POINTS...";phase="admission-enterprise-prepare";
        Qt.callLater(()=>{if(owner.phase!=="admission-enterprise-prepare"||owner.admissionEpoch!==owner.intentEpoch)return;if(!owner.validAdmissionTarget()||!owner.runAdmission({action:"prepare-enterprise",ssid:String(network.name),deviceName:String(owner.device.name),security:security},"admission-enterprise-prepare"))owner.finish("ENTERPRISE OBSERVATION NO LONGER READY");});return true;
    }
    function submitEnterprise(ap,draft){
        if(!needsEnterprise||!validAdmissionTarget()||pendingTarget.connected===true||pendingTarget.stateChanging===true||!draft||!enterpriseOffer.accessPoints.some(r=>r.path===ap?.path&&r.bssid===ap?.bssid))return false;
        const request={action:"connect-enterprise",ssid:String(pendingTarget.name),deviceName:String(device.name),security:enterpriseSecurity(pendingTarget),owner:enterpriseOffer.owner,device:enterpriseOffer.device,ap:ap.path,bssid:ap.bssid,enterprise:draft};
        if(!request.security)return false;status="CONNECTING EXACT ENTERPRISE PROFILE...";admissionEpoch=intentEpoch;return runAdmission(request,"admission-enterprise-connect");
    }
    function cancelEnterprise(){if(!needsEnterprise)return false;finish("ENTERPRISE ENTRY CANCELED");return true;}
    signal profileRestored(var previous,var profile)
    function admissionPending(){return phase.startsWith("admission");}
    function securityKey(network){
        if(network?.security===NM.WifiSecurityType.Open)return "open";
        if(network?.security===NM.WifiSecurityType.Owe)return "owe";
        if(network?.security===NM.WifiSecurityType.Sae)return "sae";
        if(personal(network))return "personal";
        if([NM.WifiSecurityType.Wpa3SuiteB192,NM.WifiSecurityType.Wpa2Eap,NM.WifiSecurityType.WpaEap].includes(network?.security))return "enterprise";
        if([NM.WifiSecurityType.StaticWep,NM.WifiSecurityType.DynamicWep,NM.WifiSecurityType.Leap].includes(network?.security))return "legacy";
        return "unknown";
    }
    function validAdmissionTarget(){
        return contextActive&&radioEnabled&&pendingDevice===device&&validTarget(pendingTarget);
    }
    function exactReceipt(a,b){
        return !!a&&!!b&&a.id===b.id&&a.path===b.path&&a.owner===b.owner&&a.version===b.version;
    }
    function validReceipt(row){
        return !!row&&typeof row.id==="string"&&/^[0-9a-f-]{36}$/i.test(row.id)&&typeof row.owner==="string"&&row.owner.length>0
            &&typeof row.path==="string"&&row.path.startsWith("/org/freedesktop/NetworkManager/Settings/")
            &&typeof row.version==="string"&&/^\d+$/.test(row.version);
    }
    function scrubAdmissionRequest(request){
        if(request?.action!=="connect-enterprise"&&request?.action!=="password-for-connect")return;
        if(admissionRequest!==request)return;
        const clean=Object.assign({},request);delete clean.enterprise;delete clean.password;admissionRequest=clean;
    }
    function runAdmission(request,nextPhase){
        if(admissionInFlight||admissionWorker.running)return false;
        phase=nextPhase;admissionRequest=request;admissionInFlight=true;admissionNoSecrets=false;
        admissionOutputSeen=false;admissionExitSeen=false;admissionExitOk=false;admissionReply="";
        const epoch=admissionEpoch,serial=++admissionSerial;
        actionDeadline.restart();
        if(admissionTransport){admissionTransport.submit(request,result=>owner.finishAdmission(result,epoch,serial));scrubAdmissionRequest(request);}
        else admissionWorker.running=true;
        return true;
    }
    function beginAdmission(network,continuation=null){
        if(admissionInFlight||admissionWorker.running)return false;
        pendingDevice=device;pendingTarget=network;admissionContinuation=continuation;dispatchKind="";
        admissionEpoch=intentEpoch;admissionChoices=[];admissionCandidate=null;admissionDevicePath="";admissionDeviceActive=false;savedCredentialChoice=false;
        status="CHECKING SAVED PROFILE TRASH...";
        const ids=[...new Set((network.nmSettings??[]).map(p=>String(p?.uuid??"")).filter(x=>/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(x)))];
        return runAdmission({action:"plan-wifi-connect",ssid:String(network.name??""),deviceName:String(device?.name??""),security:securityKey(network),profileIds:ids},continuation?"admission-password":"admission");
    }
    function dispatchExactCandidate(row,restoring){
        if(!validReceipt(row)||row.active===true||!validAdmissionTarget()||pendingTarget.connected===true||pendingTarget.stateChanging===true||admissionEpoch!==intentEpoch||!admissionDevicePath.startsWith("/org/freedesktop/NetworkManager/Devices/")){finish("EXACT PROFILE NO LONGER READY // CHOOSE AGAIN");return false;}
        admissionCandidate=row;admissionChoices=[];
        const epoch=admissionEpoch,request={action:restoring?"restore-for-connect":"activate",owner:row.owner,path:row.path,id:row.id,version:row.version};
        if(restoring)request.confirmed=true;else request.device=admissionDevicePath;
        status=restoring?"RESTORING EXACT PROFILE // NOT CONNECTING YET":"CONNECTING EXACT SAVED PROFILE...";
        phase=restoring?"admission-restore":"admission-activate";
        // Exit of the preceding helper and its stdout collector may settle
        // in one event turn. Never restart its Process before it has retired.
        Qt.callLater(()=>{
            if(epoch!==owner.intentEpoch||epoch!==owner.admissionEpoch||!owner.admissionPending())return;
            if(!owner.validAdmissionTarget()||owner.pendingTarget.connected===true||owner.pendingTarget.stateChanging===true){owner.finish("NETWORK STATE CHANGED // CHOOSE AGAIN");return;}
            if(!owner.runAdmission(request,restoring?"admission-restore":"admission-activate"))owner.finish("EXACT PROFILE COMMAND UNAVAILABLE // CHOOSE AGAIN");
        });
        return true;
    }
    function switchingFromOther(network){
        return admissionDeviceActive||(networks??[]).some(n=>n!==network&&n?.device===device&&n.connected===true);
    }
    function secured(network){return ["personal","sae","enterprise","legacy"].includes(securityKey(network));}
    function openSavedDecision(row=null){
        admissionCandidate=row;savedCredentialChoice=true;phase="password";dispatchKind="";
        status="ENTER PASSWORD OR USE SAVED CREDENTIALS // CURRENT LINK NOT CHANGED";
        return true;
    }
    function reviewExactCandidate(row){
        if(row?.trash===true)return dispatchExactCandidate(row,true);
        if(!validReceipt(row)||row.active===true||!validAdmissionTarget()||pendingTarget.connected===true||pendingTarget.stateChanging===true){finish("EXACT PROFILE NO LONGER READY // CHOOSE AGAIN");return false;}
        if(switchingFromOther(pendingTarget)&&secured(pendingTarget))return openSavedDecision(row);
        return dispatchExactCandidate(row,false);
    }
    function useSavedCredentials(){
        const network=pendingTarget;
        if(!canUseSavedCredentials||!validAdmissionTarget()||network.connected===true||network.stateChanging===true)return false;
        savedCredentialChoice=false;
        if(admissionCandidate)return dispatchExactCandidate(admissionCandidate,false);
        if(network.known!==true){finish("SAVED CREDENTIALS NO LONGER OBSERVED // CHOOSE AGAIN");return false;}
        return dispatchStart(network,true);
    }
    function chooseAdmissionCandidate(row){
        if(phase!=="admission-choice"||!validAdmissionTarget())return false;
        const exact=admissionChoices.find(c=>exactReceipt(c,row));
        return !!exact&&reviewExactCandidate(exact);
    }
    function cancelAdmission(message="CONNECTION INTENT CANCELED"){
        if(!admissionPending())return false;
        intentEpoch++;queuedTarget=null;queuedEpoch=-1;admissionContinuation=null;admissionChoices=[];
        // A restoration/activation already in flight owns its exact receipt.
        // Let it finish; never dispatch a subsequent activation for this epoch.
        if(admissionInFlight){status=message;return true;}
        finish(message);return true;
    }
    function validRestoreReceipt(before,row){
        return validReceipt(row)&&row.id===before?.id&&row.owner===before.owner&&row.path===before.path&&row.version!==before.version&&!row.trashState&&row.active!==true;
    }
    function finishAdmission(result,epoch,serial){
        if(!admissionPending()||!admissionInFlight||epoch!==admissionEpoch||serial!==admissionSerial)return;
        admissionInFlight=false;admissionRequest=null;actionDeadline.stop();
        if(phase==="admission-restore"&&result?.ok===true&&validRestoreReceipt(admissionCandidate,result.profile))profileRestored(admissionCandidate,result.profile);
        if(epoch!==intentEpoch){finish("CONNECTION INTENT SUPERSEDED",result?.ok===true);return;}
        const network=pendingTarget;
        if(!validAdmissionTarget()){finish("NETWORK NO LONGER OBSERVED // CHOOSE AGAIN");return;}
        if(result?.ok!==true){finish(result?.notice??"PROFILE ADMISSION UNAVAILABLE // REFRESH");return;}
        if(phase!=="admission-activate"&&phase!=="admission-enterprise-connect"&&(network.connected===true||network.stateChanging===true)){finish(network.connected===true?"ALREADY CONNECTED // DEVICE READBACK":"NETWORK STATE CHANGED // CHOOSE AGAIN",network.connected===true);return;}
        if(phase==="admission-enterprise-prepare"){
            if(typeof result.owner!=="string"||typeof result.device!=="string"||!Array.isArray(result.accessPoints)||!result.accessPoints.length||!result.template){finish("ENTERPRISE OBSERVATION UNVERIFIED");return;}
            enterpriseOffer=result;phase="enterprise";status="ENTER EAP SECURITY // NOT CONNECTING";return;
        }
        if(phase==="admission-enterprise-connect"){
            const row=result.profile;if(!validReceipt(row)||row.owner!==enterpriseOffer?.owner||row.ssid!==String(network.name)||row.security!=="wpa-eap"){finish("ENTERPRISE CONNECTION RECEIPT UNVERIFIED // REFRESH");return;}
            finish(result.notice??"ENTERPRISE ACTIVATION REQUESTED",row.active===true);return;
        }
        if(phase==="admission-restore"){
            const before=admissionCandidate,row=result.profile;
            if(!validRestoreReceipt(before,row)){finish("RESTORE RECEIPT UNVERIFIED // CHOOSE AGAIN");return;}
            reviewExactCandidate(row);return;
        }
        if(phase==="admission-password-update"){
            const before=admissionCandidate,row=result.profile;
            if(!validRestoreReceipt(before,row)){finish("PASSWORD UPDATE RECEIPT UNVERIFIED // CHOOSE AGAIN");return;}
            dispatchExactCandidate(row,false);return;
        }
        if(phase==="admission-activate"){
            const expected=admissionCandidate,row=result.profile;
            if(!validReceipt(row)||row.id!==expected?.id||row.owner!==expected.owner||row.path!==expected.path){finish("CONNECTION RECEIPT UNVERIFIED // REFRESH");return;}
            if(row.active!==true&&row.passwordEditable===true&&personal(network)&&(admissionNoSecrets||String(result.notice??"").startsWith("ACTIVATION FAILED")||String(result.notice??"").startsWith("ACTIVATION ENDED"))){
                admissionCandidate=row;savedCredentialChoice=false;phase="password";dispatchKind="";
                status="SAVED CONNECTION FAILED // ENTER PASSWORD OR CANCEL";return;
            }
            finish(result.notice??"EXACT PROFILE ACTIVATION REQUESTED",row.active===true);return;
        }
        const next=admissionContinuation;admissionContinuation=null;admissionDeviceActive=result.deviceActive===true;
        if(result.route==="native"){
            if(next){phase="password";next();}
            else dispatchStart(network,false,result.savedKnown!==false);
            return;
        }
        // A password continuation was approved for the original native
        // object, not for a newly discovered saved/trashed profile.
        if(next){finish("SAVED PROFILE CHANGED // CONNECT AGAIN");return;}
        admissionDevicePath=String(result.device??"");
        if(result.route==="choose"&&Array.isArray(result.candidates)&&result.candidates.length>1&&result.candidates.every(validReceipt)){
            admissionChoices=result.candidates;phase="admission-choice";status=result.notice??"CHOOSE EXACT SAVED PROFILE";actionDeadline.restart();return;
        }
        if((result.route==="restore"||result.route==="activate")&&validReceipt(result.profile)){
            reviewExactCandidate(result.profile);return;
        }
        finish("PROFILE PLAN UNVERIFIED // CHOOSE AGAIN");
    }
    function settleAdmission(){
        if(!admissionExitSeen||!admissionOutputSeen)return;
        let result=null;try{result=JSON.parse(admissionReply)}catch(_){}
        finishAdmission(admissionExitOk?result:null,admissionEpoch,admissionSerial);
    }
    Process{
        id:admissionWorker
        command:["/usr/bin/python3","-B",Quickshell.shellPath("scripts/network/wifi_profiles.py")]
        stdinEnabled:true
        onStarted:if(owner.admissionInFlight&&owner.admissionRequest){if(owner.admissionEpoch!==owner.intentEpoch||!owner.validAdmissionTarget()){owner.finish("CONNECTION INTENT CANCELED // NO REQUEST SENT");return;}const request=owner.admissionRequest;write(JSON.stringify(request)+"\n");owner.scrubAdmissionRequest(request);}
        stdout:StdioCollector{onStreamFinished:{owner.admissionReply=text;owner.admissionOutputSeen=true;owner.settleAdmission()}}
        onExited:(code,status)=>{owner.admissionExitSeen=true;owner.admissionExitOk=code===0&&status===0;owner.settleAdmission()}
    }
    // Native objects cease being listed when scanning stops; keep only a bounded
    // in-memory observation record, never a secret or a name-based action target.
    property var displayRows:[]
    property var cacheDevice:null
    property bool retentionBoundary:false
    property bool observedScannerEnabled:false
    // Preserve exact active-scan membership at each raw receipt, even when
    // the display has not yet flushed. A disappearance during an active scan
    // must never become an actionable retained target at external Stop.
    property var lastActiveScanNetworks:null
    function rememberActiveScanMembers(){
        // Raw snapshot only; filtering QObject properties and building the
        // Set belongs to the coalesced projection or actual stop boundary.
        lastActiveScanNetworks=(networks??[]).slice();
    }
    function noteScannerChange(){
        const on=device?.scannerEnabled===true;
        if(!on&&observedScannerEnabled){retentionBoundary=true;retentionBoundaryTimer.restart();}
        observedScannerEnabled=on;refreshRows();
    }
    property int intentEpoch:0
    property var queuedTarget:null
    property int queuedEpoch:-1
    property bool queuedWasConnected:false
    property string dispatchKind:""
    // The native raw network list remains immediate action authority.
    // During a scanner result burst only the display projection is coalesced:
    // a one-shot (not a restarted debounce) publishes the latest sample
    // within a bounded 40ms window and has no idle/continuous timer.
    function queueScanRows(){
        if(!scanRowsDelay.running)scanRowsDelay.start();
    }
    function sameDisplayRecord(a,b){
        return !!a&&!!b&&a.native===b.native&&a.name===b.name&&a.security===b.security
            &&(a.signalStrength===b.signalStrength||Number.isNaN(a.signalStrength)&&Number.isNaN(b.signalStrength))
            &&a.known===b.known&&a.retained===b.retained&&a.actionRetained===b.actionRetained;
    }
    function publishDisplayRows(next){
        if(next.length!==displayRows.length||next.some((row,i)=>row!==displayRows[i]))displayRows=next;
    }
    function refreshRows(){
        // Scanner/device/radio boundaries and explicit Stop flush immediately.
        // Retention must snapshot native objects before their list disappears.
        scanRowsDelay.stop();
        if(!radioEnabled||!device){publishDisplayRows([]);cacheDevice=device;lastActiveScanNetworks=null;return;}
        if(cacheDevice!==device){publishDisplayRows([]);cacheDevice=device;lastActiveScanNetworks=null;observedScannerEnabled=device.scannerEnabled===true;}
        const current=(networks??[]).filter(n=>n&&n.device===device);
        const currentSet=new Set(current);
        const activeScan=device.scannerEnabled===true;
        if(activeScan)lastActiveScanNetworks=current;
        const lastActiveScanMembers=!activeScan&&lastActiveScanNetworks?new Set(lastActiveScanNetworks):null;
        const old=displayRows;
        const oldByNative=new Map(), reused=new Set();
        for(const r of old)if(r.native&&!oldByNative.has(r.native))oldByNative.set(r.native,r);
        const next=[], nextByNative=new Map(), byName=new Map();
        function group(name,security,create){
            let securities=byName.get(name);
            if(!securities&&create){securities=new Map();byName.set(name,securities);}
            let rows=securities?.get(security);
            if(!rows&&create){rows={items:[],cursor:0};securities.set(security,rows);}
            return rows;
        }
        function append(candidate,previous){
            // Unchanged exact rows keep their original record object. That
            // avoids rebinding every visible label, mask and control on a scan.
            const row=sameDisplayRecord(previous,candidate)&&!reused.has(previous)?previous:candidate;
            if(row===previous)reused.add(previous);
            next.push(row);
            if(row.native&&!nextByNative.has(row.native))nextByNative.set(row.native,row);
            group(row.name,row.security,true).items.push(row);
        }
        for(const n of current.slice(0,128)){
            append({native:n,name:String(n.name??"").slice(0,256),security:n.security,
                signalStrength:n.signalStrength,known:n.known===true,retained:false,actionRetained:false},oldByNative.get(n));
        }
        for(const r of old){
            if(next.length>=128)break;
            if(currentSet.has(r.native)||group(r.name,r.security,false))continue;
            append({native:r.native,name:r.name,security:r.security,signalStrength:r.signalStrength,known:r.known,retained:true,
                actionRetained:!activeScan&&!!r.native&&!r.known&&(r.actionRetained||(!r.retained&&(retentionBoundary||observedScannerEnabled)&&lastActiveScanMembers?.has(r.native)===true))},r);
        }
        // Same exact-native-first order and previous name/security fallback
        // for presentation only. Duplicate native AP names remain distinct;
        // no string identity ever becomes a connection action target.
        const ordered=[], used=new Set();
        function take(row){if(row&&!used.has(row)){used.add(row);ordered.push(row);}}
        for(const r of old){
            const exact=r.native?nextByNative.get(r.native):null;
            if(exact){take(exact);continue;}
            const bucket=group(r.name,r.security,false);
            if(!bucket)continue;
            while(bucket.cursor<bucket.items.length&&used.has(bucket.items[bucket.cursor]))bucket.cursor++;
            if(bucket.cursor<bucket.items.length)take(bucket.items[bucket.cursor++]);
        }
        for(const n of next)take(n);
        publishDisplayRows(ordered.filter(n=>!n.retained).concat(ordered.filter(n=>n.retained)));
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
    readonly property bool scanAvailable:contextActive&&radioEnabled&&hardwareEnabled&&!radioPending&&!!device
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
                     ||(personal(network)&&typeof network.connectWithPsk==="function")||(requireProfileAdmission&&securityKey(network)!=="unknown")));
    }
    function finish(message,verified=false) {
        actionDeadline.stop();
        const queued=queuedTarget,epoch=queuedEpoch,wasConnected=queuedWasConnected;
        queuedTarget=null;queuedEpoch=-1;queuedWasConnected=false;
        admissionContinuation=null;admissionChoices=[];admissionCandidate=null;admissionDevicePath="";admissionDeviceActive=false;savedCredentialChoice=false;enterpriseOffer=null;admissionRequest=null;admissionInFlight=false;admissionSerial++;const checking=admissionPending();phase="idle";pendingTarget=null;pendingDevice=null;dispatchKind="";if(checking&&admissionWorker.running)admissionWorker.running=false;
        status=message;
        if(queued&&verified&&epoch===intentEpoch)Qt.callLater(()=>{
            if(epoch===intentEpoch&&contextActive){if(!validTarget(queued)||(queued.connected===true)!==wasConnected||!start(queued))status="QUEUED NETWORK NO LONGER READY // CHOOSE AGAIN";}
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
        if((phase==="connecting"||phase==="password"||phase==="enterprise")&&network.connected===true){
            finish(network.known===true?"CONNECTED // SAVED PROFILE OBSERVED":"CONNECTED // DEVICE READBACK",true);return;
        }
    }
    function request(network) {
        if(!canRequest(network))return false;
        intentEpoch++;
        if(admissionPending()&&admissionInFlight){
            queuedTarget=network;queuedEpoch=intentEpoch;queuedWasConnected=network.connected===true;admissionContinuation=null;admissionChoices=[];
            status="SWITCH QUEUED // WAITING FOR EXACT PROFILE RECEIPT";return true;
        }
        // Updating an existing profile PSK is an asynchronous write followed
        // by activation in Quickshell; do not race another activation with it.
        // Accept the latest different row immediately and dispatch once that
        // native operation settles, never retaining a queued password.
        if(dispatchKind==="profile-psk"){
            queuedTarget=network;queuedEpoch=intentEpoch;queuedWasConnected=network.connected===true;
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
    function dispatchStart(network,approvedSaved=false,observedSaved=true){
        if(!contextActive||!radioEnabled||!validTarget(network)||network.stateChanging===true){finish("NETWORK NO LONGER READY // CHOOSE AGAIN");return false;}
        pendingDevice=device;pendingTarget=network;
        const disconnecting=network.connected===true;
        if(!disconnecting&&!approvedSaved&&switchingFromOther(network)&&secured(network)&&network.known===true){
            if(observedSaved)return openSavedDecision();
            if(personal(network)){phase="password";dispatchKind="";status="PASSWORD REQUIRED // CURRENT LINK NOT CHANGED";return true;}
        }
        // Unknown secured networks must never start a native activation before
        // the user explicitly supplies credentials; existing link stays up.
        if(!disconnecting&&network.known!==true&&personal(network)){
            phase="password";dispatchKind="";status="PASSWORD REQUIRED // NOT CONNECTING";return true;
        }
        if(!disconnecting&&network.known!==true&&enterpriseSecurity(network))return prepareEnterprise(network);
        if(!disconnecting&&network.known!==true&&!openNetwork(network)){finish("NO EXACT SAVED PROFILE // USE CONNECTION EDITOR");return false;}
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
        if(!canEnterPassword||typeof value!=="string"||!validTarget(pendingTarget)
            ||pendingTarget.stateChanging===true||!value.length||value.length>256)return false;
        if(admissionCandidate?admissionCandidate.security==="sae":pendingTarget.security===NM.WifiSecurityType.Sae)
            return !/[\u0000\r\n]/.test(value); // SAE differs from WPA-PSK.
        return /^[\x20-\x7e]{8,63}$/.test(value)||/^[a-fA-F0-9]{64}$/.test(value);
    }
    function submitPassword(value) {
        const network=pendingTarget;
        if(!contextActive||!radioEnabled||!validPassword(value)||pendingDevice!==device)return false;
        if(admissionCandidate){
            const row=admissionCandidate;
            if(!validReceipt(row)||!validAdmissionTarget()||row.active===true||admissionEpoch!==intentEpoch)return false;
            savedCredentialChoice=false;status="SAVING EXACT PROFILE PASSWORD // CURRENT LINK NOT CHANGED";
            return runAdmission({action:"password-for-connect",owner:row.owner,path:row.path,id:row.id,version:row.version,password:value},"admission-password-update");
        }
        if(typeof network?.connectWithPsk!=="function")return false;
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
        if(phase==="admission-activate"&&reason===NM.ConnectionFailReason.NoSecrets){admissionNoSecrets=true;return;}
        if(queuedTarget){finish("PREVIOUS CONNECTION FAILED // SWITCHING",true);return;}
        if(reason===NM.ConnectionFailReason.NoSecrets&&phase==="connecting"
                &&contextActive&&radioEnabled&&validTarget(pendingTarget)&&pendingDevice===device
                &&personal(pendingTarget)&&typeof pendingTarget.connectWithPsk==="function"){
            actionDeadline.stop();savedCredentialChoice=false;phase="password";dispatchKind="";status="PASSWORD REQUIRED OR REJECTED";return;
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
    function confirmScan(){
        if(!scanActive||scanDevice?.scannerEnabled!==true)return false;
        // Quickshell's scanner is a continuous native request owner. The
        // watchdog is only for readback admission, never a scan lifetime.
        scanDeadline.stop();scanConfirmed=true;
        scanNotice=scanOwned?"SCAN ENABLED // STOP TO END":"EXTERNAL SCANNER ACTIVE // OBSERVING";
        return true;
    }
    function requestScan() {
        if(!scanAvailable||scanActive)return false;
        const alreadyScanning=device.scannerEnabled===true;
        scanDevice=device;scanOwned=!alreadyScanning;scanConfirmed=false;
        if(alreadyScanning)return confirmScan();
        scanNotice="SCAN REQUESTED // VERIFYING";scanDeadline.restart();
        try{scanDevice.scannerEnabled=true;}
        catch(_){stopScan("SCAN REQUEST REFUSED");return false;}
        confirmScan();
        return true;
    }
    function stopScan(message=scanConfirmed?(scanOwned?"SCAN STOPPED // OBSERVATIONS RETAINED":"STOPPED OBSERVING // EXTERNAL SCANNER LEFT ACTIVE"):"SCAN STOPPED // NOT CONFIRMED") {
        const observed=scanDevice,owned=scanOwned;
        scanDeadline.stop();scanOwned=false;scanConfirmed=false;scanDevice=null;
        // Never switch another device's scanner off, nor a scanner which
        // was already active before this explicit user-controlled session.
        if(observed&&owned&&observed.scannerEnabled===true)try{if(observed===device)refreshRows();retentionBoundary=true;observed.scannerEnabled=false;retentionBoundaryTimer.restart();if(observed.scannerEnabled===true&&message)message="SCAN STOP NOT VERIFIED // DEVICE STILL ACTIVE";}catch(_){if(message)message="SCAN STOP NOT VERIFIED";}
        if(message)scanNotice=message;
    }
    onRadioEnabledChanged:{
        refreshRows();settleRadio();
        if(!radioEnabled){stopScan("");scanNotice="";if(pendingTarget){if(admissionPending())cancelAdmission("RADIO OFF // CONNECTION CANCELED");else finish("RADIO OFF // CONNECTION NOT VERIFIED");}}
    }
    onHardwareEnabledChanged:if(!hardwareEnabled&&scanActive)stopScan("HARDWARE BLOCK // SCAN STOPPED");
    onContextActiveChanged:if(!contextActive){intentEpoch++;queuedTarget=null;queuedEpoch=-1;stopScan("");scanNotice="";if(needsPassword)cancelPassword();else if(needsEnterprise)cancelEnterprise();else if(admissionPending()){cancelAdmission("PROFILE ADMISSION CANCELED");}}
    onDeviceChanged:{
        refreshRows();
        if(scanDevice&&scanDevice!==device)stopScan("SCAN TARGET CHANGED");
        if(pendingTarget&&pendingDevice!==device){if(admissionPending())cancelAdmission("NETWORK TARGET CHANGED // CONNECTION CANCELED");else finish("NETWORK TARGET CHANGED // RESULT UNVERIFIED");}
    }
    onNetworksChanged:{if(device?.scannerEnabled===true&&radioEnabled&&cacheDevice===device){rememberActiveScanMembers();queueScanRows();}else refreshRows();if(pendingTarget&&!validTarget(pendingTarget)){if(admissionPending())cancelAdmission("NETWORK NO LONGER OBSERVED // CONNECTION CANCELED");else finish("NETWORK NO LONGER OBSERVED // RESULT UNVERIFIED");}}
    onPendingTargetChanged:if(!pendingTarget&&phase!=="idle"){if(admissionPending())cancelAdmission("NETWORK OBJECT RETIRED // CONNECTION CANCELED");else finish("NETWORK OBJECT RETIRED // RESULT UNVERIFIED")}
    onScanDeviceChanged:if(!scanDevice&&(scanOwned||scanConfirmed)){scanDeadline.stop();scanOwned=false;scanConfirmed=false;scanNotice="SCAN TARGET RETIRED";}
    Component.onDestruction:stopScan("")

    Timer{id:actionDeadline;interval:30000;repeat:false;onTriggered:owner.finish("CONNECTION RESULT NOT VERIFIED // NO AUTOMATIC RETRY")}
    Timer{id:scanRowsDelay;interval:40;repeat:false;onTriggered:owner.refreshRows()}
    Timer{id:scanDeadline;interval:12000;repeat:false;onTriggered:if(owner.scanActive&&!owner.scanConfirmed)owner.stopScan("SCAN ENABLE NOT VERIFIED // TRY AGAIN")}
    Timer{id:retentionBoundaryTimer;interval:0;repeat:false;onTriggered:owner.retentionBoundary=false}
    Timer{id:radioDeadline;interval:8000;repeat:false;onTriggered:{owner.radioExpected=null;owner.radioNotice="RADIO RESULT NOT VERIFIED";}}
    Connections{
        target:owner.device
        ignoreUnknownSignals:true
        function onScannerEnabledChanged(){
            owner.noteScannerChange();
        }
    }
    Connections{
        target:owner.scanDevice
        ignoreUnknownSignals:true
        function onScannerEnabledChanged(){
            if(owner.scanDevice?.scannerEnabled===true)owner.confirmScan();
            else if(owner.scanConfirmed)owner.stopScan("SCANNER STOPPED // DEVICE READBACK");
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
