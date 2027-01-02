import QtQuick
import Quickshell
import Quickshell.Io

// One explicit profile command at a time. No background scan or auto-retry.
Item {
    id:owner
    property var transport:null // synthetic isolated fixture only
    property var pending:null
    property var profiles:[]
    property var trashedProfiles:[]
    property int trashMissingCount:0
    property var devices:[]
    property var hotspotDevices:[]
    property var hotspotProfiles:[]
    property string hotspotOwner:""
    property bool hotspotUnknown:true
    property string hotspotNotice:""
    property var enterpriseTemplate:null
    property var parentChoices:[]
    property var mobileProviders:[]
    property var vpnProfiles:[]
    property var firewallZones:[]
    property string ownerToken:""
    property string notice:""
    property bool outcomeUnknown:false
    property bool exited:false
    property bool outputSeen:false
    property bool exitOk:false
    property string hotspotReadPhase:"idle"
    readonly property bool busy:pending!==null
    signal settled(bool ok,var result,string action)
    function submit(request) {
        if(busy||worker.running||!request)return false
        pending=JSON.parse(JSON.stringify(request))
        if(pending.action==="hotspot-list")hotspotReadPhase="running"
        else if(pending.action.startsWith("hotspot-"))hotspotReadPhase="idle"
        const exactPending=pending
        notice="WAITING FOR NETWORKMANAGER..."
        exited=false;outputSeen=false;exitOk=false
        deadline.restart()
        if(transport)transport.submit(pending,result=>{if(owner.pending===exactPending)owner.finish(result)})
        else worker.running=true
        return true
    }
    // A Connect helper may restore a row through the same native quarantine
    // owner. Adopt only a verified exact prior cache receipt; this is not a
    // writer or permission to activate the profile.
    function observeRestored(previous,profile){
        if(busy||!previous||!profile||profile.id!==previous.id||profile.path!==previous.path||profile.owner!==previous.owner||typeof profile.version!=="string"||profile.version===previous.version||profile.trashState)return false;
        if(!trashedProfiles.some(r=>r.id===previous.id&&r.path===previous.path&&r.owner===previous.owner&&r.version===previous.version))return false;
        trashedProfiles=trashedProfiles.filter(r=>r.id!==previous.id);profiles=profiles.filter(r=>r.id!==previous.id).concat([profile]);return true;
    }
    function readHotspots(){return submit({action:"hotspot-list"})}
    function hotspotIdentity(device){return {path:device.path,name:device.name,permanentMac:device.permanentMac}}
    function createHotspot(device,ssid,password){return !hotspotUnknown&&!!device&&submit({action:"hotspot-create",owner:hotspotOwner,adapter:hotspotIdentity(device),ssid:ssid,security:"wpa-psk",password:password})}
    function startHotspot(row,device){return !hotspotUnknown&&!!row&&!!device&&submit({action:"hotspot-start",owner:row.owner,id:row.id,path:row.path,version:row.version,adapter:hotspotIdentity(device)})}
    function stopHotspot(row){return !hotspotUnknown&&!!row&&submit({action:"hotspot-stop",owner:row.owner,id:row.id,path:row.path,version:row.version,confirmed:true})}
    function readTrash(){return submit({action:"list-trash"})}
    function readType(type){return submit({action:"read-type",type:type})}
    function controllerMember(parent,operation,draft,member){if(!parent||!draft)return false;const r={action:"controller-member",owner:parent.owner,path:parent.path,id:parent.id,version:parent.version,operation:operation,draft:draft};if(operation!=="add"){if(!member)return false;r.member={owner:member.owner,path:member.path,id:member.id,version:member.version}}return submit(r);}
    function prepareCreate(type){return submit({action:"prepare-create",type:type})}
    function createProfile(type,draft){return !outcomeUnknown&&!!ownerToken&&submit({action:"create-profile",type:type,owner:ownerToken,draft:draft})}
    function read(type){return submit({action:"list",type:type})}
    function readTeamConfig(row){return !!row&&!row.newDraft&&submit({action:"read-team-config",owner:row.owner,path:row.path,id:row.id,version:row.version})}
    function readProxy(row){return !!row&&!row.newDraft&&submit({action:"read-proxy",owner:row.owner,path:row.path,id:row.id,version:row.version})}
    function edit(row,draft){return submit({action:"edit",owner:row.owner,path:row.path,id:row.id,version:row.version,draft:draft})}
    function replacePassword(row,password){return submit({action:"password",owner:row.owner,path:row.path,id:row.id,version:row.version,password:password})}
    function applyWifiSecurity(row,draft){return !!row&&!!draft&&submit({action:"wifi-security",owner:row.owner,path:row.path,id:row.id,version:row.version,draft:draft})}
    function applyEnterprise(row,draft){return !!row&&!!draft&&submit({action:"enterprise",owner:row.owner,path:row.path,id:row.id,version:row.version,draft:draft})}
    function disconnect(row){return submit({action:"disconnect",owner:row.owner,path:row.path,id:row.id,version:row.version,confirmed:true})}
    function activate(row,device){return submit({action:"activate",owner:row.owner,path:row.path,id:row.id,version:row.version,device:device})}
    function createHidden(ssid,security,password,connect,device,enterprise=null){const r={action:"create-hidden",owner:ownerToken,device:device,ssid:ssid,security:security,password:password,connect:connect};if(enterprise!==null)r.enterprise=enterprise;return submit(r)}
    function trash(row){return !!row&&submit({action:"trash",owner:row.owner,path:row.path,id:row.id,version:row.version,confirmed:true})}
    function restore(row){return !!row&&submit({action:"restore",owner:row.owner,path:row.path,id:row.id,version:row.version,confirmed:true})}
    function burnTrashed(row){return !!row&&submit({action:"burn-trashed",owner:row.owner,path:row.path,id:row.id,version:row.version,confirmed:true})}
    function remove(row){return submit({action:"delete",owner:row.owner,path:row.path,id:row.id,version:row.version,confirmed:true})}
    function finish(result){
        if(!pending)return
        const request=pending
        deadline.stop();pending=null
        if(request.action.startsWith("hotspot-")){
            let ok=result?.ok===true&&Array.isArray(result.devices)
            if(request.action==="hotspot-list"){
                ok=ok&&Array.isArray(result.profiles)&&typeof result.owner==="string";
                if(ok){hotspotProfiles=result.profiles;hotspotOwner=result.owner;}
            }else{
                const row=result?.profile;
                ok=ok&&!!row&&row.owner===request.owner&&typeof row.id==="string"&&typeof row.path==="string"&&typeof row.version==="string"&&(request.action==="hotspot-create"?!row.active:row.id===request.id&&row.path===request.path);
                if(ok)hotspotProfiles=hotspotProfiles.filter(r=>r.id!==row.id).concat([row]);
            }
            if(ok)hotspotDevices=result.devices;
            if(request.action==="hotspot-list")hotspotReadPhase=ok?"success":"failure";
            hotspotUnknown=!ok;
            hotspotNotice=typeof result?.notice==="string"?result.notice:"HOTSPOT OUTCOME UNKNOWN // REFRESH";
            notice=hotspotNotice;settled(ok,result,request.action);return;
        }
        const ok=result?.ok===true&&(request.action!=="read-proxy"||(result.proxyDetails?.id===request.id&&result.proxyDetails?.version===request.version))
            &&(request.action!=="read-type"||(result.type===request.type&&Array.isArray(result.devices)&&Array.isArray(result.savedProfiles)))
            &&(request.action!=="prepare-create"||(result.type===request.type&&result.template?.newDraft===true&&result.template.type===request.type&&typeof result.owner==="string"))
            &&(request.action!=="create-profile"||(result.profile?.type===request.type&&result.profile.owner===request.owner&&typeof result.profile.id==="string"&&typeof result.profile.path==="string"&&typeof result.profile.version==="string"&&!result.profile.active&&!result.profile.autoconnect))
            &&(!["enterprise","wifi-security"].includes(request.action)||(result.profile?.id===request.id&&result.profile?.owner===request.owner&&result.profile?.path===request.path&&typeof result.profile?.version==="string"&&result.profile.version!==request.version))
            &&(!["trash","restore"].includes(request.action)||(result.profile?.id===request.id&&result.profile?.owner===request.owner&&result.profile?.path===request.path&&typeof result.profile?.version==="string"&&(result.profile.version!==request.version||request.action==="restore"&&result.reconciled===true)&&(request.action==="trash"?result.profile.trashState==="TRASHED":!result.profile.trashState)))
            &&(request.action!=="burn-trashed"||result.id===request.id)
            &&(request.action!=="read-team-config"||(result.teamConfig?.id===request.id&&result.teamConfig?.owner===request.owner&&result.teamConfig?.path===request.path&&result.teamConfig?.version===request.version&&typeof result.teamConfig.raw==="string"))
            &&(request.action!=="controller-member"||(result.profile?.id===request.id&&result.profile.owner===request.owner&&result.profile.path===request.path&&result.profile.version===request.version&&Array.isArray(result.profile.members)&&!!result.member?.id))
        notice=typeof result?.notice==="string"?result.notice:(ok?"SAVED PROFILES LOADED":"OUTCOME UNKNOWN // REFRESH")
        if(ok&&request.action==="list"&&Array.isArray(result.profiles)){
            profiles=result.profiles;trashedProfiles=result.trashedProfiles??[];trashMissingCount=result.trashMissingCount??0;devices=result.devices??[];enterpriseTemplate=result.enterpriseTemplate??null;parentChoices=result.parentChoices??[];mobileProviders=result.mobileProviders??[];vpnProfiles=result.vpnProfiles??[];firewallZones=result.firewallZones??[];ownerToken=result.owner??"";outcomeUnknown=false
        }else if(ok&&request.action==="prepare-create"){
            profiles=[];devices=result.devices??[];enterpriseTemplate=result.enterpriseTemplate??null;parentChoices=result.parentChoices??[];mobileProviders=result.mobileProviders??[];vpnProfiles=result.vpnProfiles??[];firewallZones=result.firewallZones??[];ownerToken=result.owner;outcomeUnknown=false
        }else if(ok&&request.action==="create-profile"){
            profiles=profiles.concat([result.profile]);outcomeUnknown=false
        }else if(["prepare-create","create-profile"].includes(request.action)&&result?.notWritten===true){
            outcomeUnknown=false
        }else if(ok&&request.action==="list-trash"&&Array.isArray(result.trashedProfiles)){
            trashedProfiles=result.trashedProfiles;trashMissingCount=result.trashMissingCount??0;ownerToken=result.owner??"";outcomeUnknown=false
        }else if(request.action==="read-type"){
            // Passive inventory must not affect an existing mutation receipt or cache.
        }else if(ok&&["read-proxy","read-team-config"].includes(request.action)){
            outcomeUnknown=false // source is a transient explicit result, never cached in profiles
        }else if(ok&&request.action==="create-hidden"&&typeof result.profile?.id==="string"){
            profiles=profiles.concat([result.profile])
        }else if(ok&&["edit","activate","disconnect","password","enterprise","wifi-security","controller-member"].includes(request.action)&&result.profile?.id===request.id){
            profiles=profiles.map(row=>row.id===request.id?result.profile:row)
        }else if(ok&&request.action==="trash"&&result.profile?.id===request.id&&result.profile?.trashState==="TRASHED"){
            profiles=profiles.filter(row=>row.id!==request.id);trashedProfiles=trashedProfiles.filter(row=>row.id!==request.id).concat([result.profile]);outcomeUnknown=false
        }else if(ok&&request.action==="restore"&&result.profile?.id===request.id&&!result.profile?.trashState){
            trashedProfiles=trashedProfiles.filter(row=>row.id!==request.id);profiles=profiles.filter(row=>row.id!==request.id).concat([result.profile]);outcomeUnknown=false
        }else if(ok&&request.action==="burn-trashed"&&result.id===request.id){
            trashedProfiles=trashedProfiles.filter(row=>row.id!==request.id);outcomeUnknown=false
        }else if(ok&&request.action==="delete"&&result.id===request.id){
            profiles=profiles.filter(row=>row.id!==request.id)
        }else{
            outcomeUnknown=true
        }
        settled(ok,result,request.action)
    }
    Timer{id:deadline;interval:30000;repeat:false;onTriggered:{
        if(owner.pending){owner.finish({ok:false,notice:"NETWORKMANAGER RECEIPT TIMED OUT // REFRESH"});worker.running=false}
    }}
    Process{
        id:worker
        command:["/usr/bin/python3","-B",Quickshell.shellPath("scripts/network/wifi_profiles.py")]
        stdinEnabled:true
        onStarted:if(owner.pending){
            write(JSON.stringify(owner.pending)+"\n")
            if(["create-hidden","password","hotspot-create"].includes(owner.pending.action)){
                let clean=Object.assign({},owner.pending);delete clean.password;delete clean.enterprise;owner.pending=clean
            }else if(owner.pending.action==="wifi-security"){
                let clean=Object.assign({},owner.pending);clean.draft=Object.assign({},clean.draft)
                delete clean.draft.password
                if(clean.draft.enterprise){clean.draft.enterprise=Object.assign({},clean.draft.enterprise);delete clean.draft.enterprise.password;delete clean.draft.enterprise.privateKeyPassword}
                owner.pending=clean
            }else if(owner.pending.action==="enterprise"){
                let clean=Object.assign({},owner.pending);clean.draft=Object.assign({},clean.draft)
                delete clean.draft.password;delete clean.draft.privateKeyPassword;owner.pending=clean
            }else if(["edit","create-profile"].includes(owner.pending.action)){
                let clean=Object.assign({},owner.pending);clean.draft=Object.assign({},clean.draft);
                if(clean.draft.proxy){clean.draft.proxy=Object.assign({},clean.draft.proxy);delete clean.draft.proxy.pacScript}
                if(clean.draft.link){clean.draft.link=Object.assign({},clean.draft.link);delete clean.draft.link.wakePassword;delete clean.draft.link.privateKey;if(Array.isArray(clean.draft.link.peers))clean.draft.link.peers=clean.draft.link.peers.map(p=>{const r=Object.assign({},p);delete r.presharedKey;return r})}
                if(clean.draft.dsl){clean.draft.dsl=Object.assign({},clean.draft.dsl);delete clean.draft.dsl.password}
                if(clean.draft.macsec){clean.draft.macsec=Object.assign({},clean.draft.macsec);delete clean.draft.macsec.cak}
                if(clean.draft.mobile){clean.draft.mobile=Object.assign({},clean.draft.mobile);delete clean.draft.mobile.password;delete clean.draft.mobile.pin}
                if(clean.draft.enterprise){clean.draft.enterprise=Object.assign({},clean.draft.enterprise);delete clean.draft.enterprise.password;delete clean.draft.enterprise.privateKeyPassword}
                owner.pending=clean
            }
        }
        stdout:StdioCollector{id:reply;onStreamFinished:{owner.outputSeen=true;owner.settle()}}
        onExited:(code,status)=>{owner.exited=true;owner.exitOk=code===0&&status===0;owner.settle()}
    }
    function settle(){
        if(!exited||!outputSeen||!pending)return
        let result=null
        try{result=JSON.parse(reply.text)}catch(e){}
        finish(exitOk?result:null)
    }
}
