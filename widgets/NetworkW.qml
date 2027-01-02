import QtQuick
import Qt5Compat.GraphicalEffects
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Wayland
import Quickshell.Bluetooth as Blue
import "../components"
import "../modules/NetworkReadPolicy.js" as ReadPolicy
import "FinanceChassisPolicy.js" as FinanceChassisPolicy
import "../services/tesseract/ResizeCurve.js" as ResizeCurve
import "../services/hub/ApolloHubTimePolicy.js" as LocalTime
import "NetworkRailPolicy.js" as RailPolicy
import "NetworkFavoritePolicy.js" as FavoritePolicy
import "../components/MenuKeyboardFocusPolicy.js" as MenuFocus
import "../components/WidgetContentSpatialPolicy.js" as Spatial
import qs.services.favorites

// Canonical Network window. All Wi-Fi/Ethernet observations and network
// actions belong to the existing dock; this is their visible instrument.
// BlueZ is observed only in its selected mode. Opening/switching/closing
// never enables a radio, requests discovery, connects or disconnects.
PanelWindow {
    id: root
    required property var networkSource
    property bool use24Hour:false
    property var bluetoothSource:null // injected only for isolated fixtures
    property bool menuOpen:false
    property var geometryStore:null
    property var launcherOutput:null
    property rect launcherFace:Qt.rect(0,0,0,0)
    property real dockTopReservation:0
    readonly property bool sameLauncherOutput:!!screen&&!!launcherOutput&&!!screen.name&&screen.name===launcherOutput.name
    // The compositor already reserves the dock. Our top margin is relative
    // to that usable origin, not another copy of the bar height.
    readonly property real respectedTopReservation:sameLauncherOutput&&exclusionMode!==ExclusionMode.Ignore?Math.max(0,Math.min(screen.height-1,dockTopReservation)):0
    readonly property real availableHeight:Math.max(1,(screen?.height??1080)-respectedTopReservation)
    readonly property alias placementOwner:placement
    property string selectedMode:"wifi"
    readonly property bool settingsMode:selectedMode==="settings"
    property string railSettingsPath:Quickshell.dataDir+"/network-rail-v1.json"
    readonly property alias railPreferences:railPrefs
    property string forcedRailFolder:""
    NetworkRailPreferences{id:railPrefs;storagePath:root.railSettingsPath}
    readonly property var railRows:RailPolicy.visibleRows(railPrefs.document,modes,forcedRailFolder).filter(row=>row.id!=="last-used")
    function revealCurrentFolder(){forcedRailFolder=RailPolicy.folderFor(railPrefs.document,selectedMode)}
    function toggleRailFolder(id,expanded){if(!railPrefs.writable)return false;if(forcedRailFolder===id)forcedRailFolder="";const f=railPrefs.document.folders.find(f=>f.id===id);return !!f&&(f.expanded===expanded||railPrefs.edit("expand",id,expanded));}
    property bool savedProfilesMode:false
    property bool creationMode:false
    property bool vpnImportBusy:false
    readonly property bool vpnEditorReady:vpnMode&&extraReceipt?.plugin?.protocolAvailable===true&&extraReceipt?.plugin?.editorPresent===true&&!vpnEditor.hold&&!vpnEditor.busy&&!nativeVpn.activeForm&&!nativeVpn.hold&&!vpnImportBusy
    NetworkVpnEditorSession{id:vpnEditor;onSaved:mode=>{if(root.menuOpen&&root.extraType)extraRefreshTimer.restart()}}
    // The managed body is an independently instantiated Component. Keep the
    // native transaction owner outside it; reparent only the actual view.
    property Item nativeVpnHost:null
    NetworkNativeVpnPane {
        id:nativeVpn
        parent:root.nativeVpnHost??root.contentItem
        anchors.fill:parent
        visible:root.menuOpen&&!!root.nativeVpnHost&&activeForm
        onSaved:mode=>{if(root.menuOpen&&root.extraType)extraRefreshTimer.restart()}
        onFallback:(mode,receipt)=>vpnEditor.begin(mode,receipt)
    }
    readonly property bool creationSupported:vpnEditorReady||["infiniband","mobile","dsl","bond","bridge","ip-tunnel","macsec","team","vlan","wireguard"].includes(selectedMode)
    function openCreate(){if(!menuOpen||savedProfilesMode||profiles.busy||profiles.outcomeUnknown||!creationSupported)return false;clearBurn();clearInfo();profileContext=null;if(vpnMode)return nativeVpn.begin(selectedMode,null);creationMode=true;savedProfilesMode=true;return true}
    property var profileContext:null
    property var infoRecord:null
    property var infoTarget:null
    property string infoMode:""
    property var burnContext:null
    property var burnCandidates:[]
    property var burnCandidate:null
    property var burnedReceipt:null
    property var dashboardTrashWitnesses:[]
    property string burnNotice:""
    property double burnArmedAt:0
    function clearBurn(){const button=burnContext?.button;burnContext=null;burnCandidates=[];burnCandidate=null;burnNotice="";burnArmedAt=0;if(button&&!button.burnWorking&&!button.burnTerminal){button.cancelBurn();button.resolvedKey="";}}
    function clearInfo(){infoRecord=null;infoTarget=null;infoMode="";clearBurn();}
    function isInfoSelected(record,target){return infoMode===selectedMode&&((!!target&&target===infoTarget)||infoRecord===record);}
    function selectObservation(record,target,force=false){
        if(!menuOpen||savedProfilesMode||!record)return false;
        if(isInfoSelected(record,target)&&!force){clearInfo();return true;}
        if(!isInfoSelected(record,target))clearBurn();
        infoRecord=record;infoTarget=target;infoMode=selectedMode;return true;
    }
    BurnReceiptLayer{id:inlineBurnReceipt;objectName:"networkInlineBurnReceiptLayer";parent:root.contentItem;anchors.fill:parent;visible:root.menuOpen;z:1000}
    property var profileTransport:null // isolated fixture
    NetworkSavedProfileOwner{id:profiles;transport:root.profileTransport}
    
    readonly property var wifiActions:networkSource.wifiActions??null
    Connections{target:root.wifiActions;ignoreUnknownSignals:true
        function onProfileRestored(previous,profile){
            profiles.observeRestored(previous,profile);
            root.dashboardTrashWitnesses=root.dashboardTrashWitnesses.filter(w=>!ReadPolicy.exactProfileReceipt(w.row,previous));
        }
    }
    property string actionNotice:""
    property int viewEpoch:0
    property int editorRequestEpoch:-1
    property string editorRequestMode:""
    onMenuOpenChanged:{viewEpoch++;extraReadEpoch++;if(!menuOpen){extraReadPhase=extraReadPhase==="running"?"cancelled":"idle";nativeVpn?.discard();editorRequestEpoch=-1;savedProfilesMode=false;creationMode=false;profileContext=null;recentGearType="";extraReceipt=null;clearInfo();}else {revealCurrentFolder();if(extraType)extraRefreshTimer.restart()}}
    Connections{
        target:root.networkSource;ignoreUnknownSignals:true
        function onConnectionEditorSettled(ok,notice){
            if(!root.menuOpen||root.editorRequestEpoch!==root.viewEpoch||root.selectedMode!==root.editorRequestMode)return;
            root.editorRequestEpoch=-1;root.actionNotice=notice;
            // The confirmed external process gets the desktop, not an
            // opaque Network overlay over the editor it just opened.
            if(ok)root.menuOpen=false;
        }
    }
    readonly property var modes:[
        {id:"last-used",label:"Memory"},
        {id:"bluetooth",label:"Bluetooth"},
        {id:"wifi",label:"Wi-Fi"},
        {id:"hotspot",label:"Hotspot"},
        {id:"ethernet",label:"Ethernet"},
        {id:"infiniband",label:"InfiniBand"},
        {id:"mobile",label:"Mobile Bb"},
        {id:"dsl",label:"DSL // PPPoE"},
        {id:"bond",label:"Bond"},
        {id:"bridge",label:"Bridge"},
        {id:"ip-tunnel",label:"IP Tunnel"},
        {id:"macsec",label:"MACsec"},
        {id:"team",label:"Team"},
        {id:"vlan",label:"VLAN"},
        {id:"wireguard",label:"WireGuard"},
        {id:"vpn-anyconnect",label:"Cisco AnyConnect / OpenConnect"},
        {id:"vpn-nc",label:"Juniper Network Connect"},
        {id:"vpn-gp",label:"Palo Alto Networks GlobalProtect"},
        {id:"vpn-pulse",label:"Pulse Connect Secure"},
        {id:"vpn-f5",label:"F5 BIG-IP SSL VPN"},
        {id:"vpn-fortinet",label:"Fortinet SSL VPN"},
        {id:"vpn-array",label:"Array SSL VPN"},
        {id:"vpn-openvpn",label:"OpenVPN"},
        {id:"vpn-ssh",label:"SSH VPN"},
        {id:"vpn-vpnc",label:"Cisco Compatible VPN (vpnc)"}
    ]
    readonly property bool hotspotMode:selectedMode==="hotspot"
    readonly property bool vpnMode:selectedMode.startsWith("vpn-")
    readonly property bool lastUsedMode:selectedMode==="last-used"
    property string memoryTab:"history"
    readonly property bool favoritesMode:lastUsedMode&&memoryTab==="favorites"
    readonly property string inventoryType:favoritesMode?"favorites":selectedMode
    property var favoriteStore:FavoritesDefaultStore
    readonly property var observedFavoriteWifi:(networkSource.wifiObservedNetworks??[]).map(n=>({key:FavoritePolicy.wifiKey(n?.name,wifiActions?.securityKey?.(n)??"")}))
    readonly property var displayExtraProfiles:favoritesMode?FavoritePolicy.rows(favoriteStore.favoriteKeys,extraReceipt,observedFavoriteWifi):(extraReceipt?.savedProfiles??[])
    function setMemoryTab(tab){if(!lastUsedMode||savedProfilesMode||!["history","favorites"].includes(tab)||memoryTab===tab)return false;memoryTab=tab;extraReadEpoch++;extraReadPhase=extraReadPhase==="running"?"cancelled":"idle";extraReceipt=null;extraNotice="";extraRefreshTimer.restart();return true;}
    function profileFavoriteKey(row,rows){if(!row||row.favoriteEligible===false||!FavoritePolicy.profileKey(row.id))return "";return (rows??[]).filter(r=>r.id===row.id).length===1?FavoritePolicy.profileKey(row.id):"";}
    function observationFavoriteKey(row,mode){
        if(!row)return "";
        if(mode==="bluetooth")return row.paired===true?FavoritePolicy.bluetoothKey(row.address):"";
        const n=mode==="ethernet"?row.network:row;
        const ids=[...new Set((n?.nmSettings??[]).map(p=>FavoritePolicy.profileKey(String(p?.uuid??""))).filter(k=>!!k))];
        if(mode==="wifi"){const group=FavoritePolicy.wifiKey(row.name,wifiActions?.securityKey?.(row)??"");if(group&&favoriteStore.favoriteKeys.includes(group))return group;return ids.length===1?ids[0]:group;}
        return ids.length===1?ids[0]:"";
    }

    property string recentGearType:""
    readonly property string currentGearProfileType:hotspotMode?"wifi":lastUsedMode?recentGearType:selectedMode
    function recentTime(seconds){
        if(typeof seconds!=="number"||!Number.isSafeInteger(seconds)||seconds<=0)return "TIME UNAVAILABLE";
        const reading=LocalTime.snapshot(seconds*1000,use24Hour);
        return reading.state==="ready"?reading.localDate+" "+reading.displayTime+" "+reading.utcOffsetLabel:"TIME UNAVAILABLE";
    }
    function recentTypeLabel(row){return modes.find(m=>m.id===row?.modeId)?.label??(row?.modeId==="vpn"?"VPN":"Other connection")}

    readonly property bool extraType:modes.some(m=>m.id===selectedMode)&&!["bluetooth","wifi","hotspot","ethernet"].includes(selectedMode)
    readonly property bool extraProfileEditable:["infiniband","dsl","bridge","bond","ip-tunnel","vlan","macsec","mobile","team","wireguard"].includes(selectedMode)
    function canEditExtraProfile(row){
        if(vpnMode||lastUsedMode&&String(row?.modeId??"").startsWith("vpn-")){
            return row?.editable===true&&!row.active&&!vpnEditor.busy&&!vpnEditor.hold&&!nativeVpn.activeForm&&!nativeVpn.hold&&!vpnImportBusy&&typeof row.path==="string"&&typeof row.owner==="string"&&typeof row.version==="string"&&(extraReceipt?.savedProfiles??[]).filter(r=>r.id===row.id).length===1;
        }
        if(lastUsedMode)return row?.editable===true&&typeof row.profileType==="string"&&row.profileType.length>0&&typeof row.id==="string"&&typeof row.path==="string"&&typeof row.owner==="string"&&(extraReceipt?.savedProfiles??[]).filter(r=>r.id===row.id).length===1;
        return extraProfileEditable&&(selectedMode==="mobile"?["gsm","cdma"].includes(row?.nativeType):row?.nativeType===(selectedMode==="dsl"?"pppoe":selectedMode))&&typeof row.id==="string"&&(extraReceipt?.savedProfiles??[]).filter(r=>r.id===row.id).length===1;
    }
    function openExtraProfile(row){
        if(!menuOpen||savedProfilesMode||profiles.busy||!canEditExtraProfile(row))return false;
        clearBurn();
        if(vpnMode||lastUsedMode&&String(row?.modeId??"").startsWith("vpn-"))
            return nativeVpn.begin(vpnMode?selectedMode:row.modeId,{id:row.id,path:row.path,owner:row.owner,version:row.version});
        recentGearType=lastUsedMode?row.profileType:"";
        profileContext=lastUsedMode?{ids:[row.id],title:ReadPolicy.safeObservedName(row.name),receipt:{id:row.id,path:row.path,owner:row.owner}}:{ids:[row.id],title:ReadPolicy.safeObservedName(row.name)};
        savedProfilesMode=true;return true;
    }
    property var extraReceipt:null
    property string extraNotice:""
    property string pendingExtraType:""
    property int pendingExtraEpoch:-1
    property int extraReadEpoch:0
    property string extraReadPhase:"idle"
    function refreshExtraType(){
        if(!menuOpen||!extraType||profiles.busy)return false;
        pendingExtraType=inventoryType;pendingExtraEpoch=extraReadEpoch;extraReceipt=null;extraReadPhase="running";extraNotice="READING NETWORKMANAGER INVENTORY...";
        if(!profiles.readType(inventoryType)){pendingExtraType="";pendingExtraEpoch=-1;extraReadPhase="failure";extraNotice="INVENTORY UNAVAILABLE // REFRESH";return false;}
        return true;
    }
    Timer{id:extraRefreshTimer;interval:0;repeat:false;onTriggered:root.refreshExtraType()}
    onSelectedModeChanged:{extraReadEpoch++;revealCurrentFolder();extraReceipt=null;extraNotice="";extraReadPhase=extraReadPhase==="running"?"cancelled":"idle";if(menuOpen)extraRefreshTimer.restart()}
    readonly property var bluetoothOwner:menuOpen&&selectedMode==="bluetooth"?(bluetoothSource??Blue.Bluetooth):null
    readonly property var adapter:bluetoothOwner?.defaultAdapter??null
    readonly property var bluetoothAdapters:ReadPolicy.bluetoothAdapters(bluetoothOwner)
    readonly property var bluetoothRows:ReadPolicy.bluetoothDevices(bluetoothAdapters)
    function adapterFor(row){return ReadPolicy.bluetoothAdapterFor(bluetoothAdapters,row)}
    readonly property var rows:!menuOpen?[]:selectedMode==="wifi"?(networkSource.wifiObservedNetworks??[]):selectedMode==="ethernet"?(networkSource.wiredObservedDevices??[]):selectedMode==="bluetooth"?bluetoothRows:[]
    readonly property var wifiListRows:wifiActions?.displayRows??rows
    // The wrapped Wi-Fi projection is the sole list feed when available.
    // Raw events still reach the action owner immediately, but must not
    // independently reconcile the same expensive row holders a second time.
    readonly property var projectedRows:selectedMode==="wifi"?wifiListRows:rows
    // The owner may publish a fresh observation array on every scan callback.
    // Replacing a ListView JS model destroys its delegates and loses their
    // hover/grab state even if the exact native object did not change.
    ListModel{id:visibleRows;dynamicRoles:true}
    Component{id:rowRecordHolder;QtObject{
        property var record:null
        property string mode:""
        property bool retiring:false
        property int delegateUsers:0
        function retain(){delegateUsers++}
        function release(){
            delegateUsers=Math.max(0,delegateUsers-1);
            if(retiring&&delegateUsers===0)destroy();
        }
        function retire(){
            retiring=true;
            if(delegateUsers===0)destroy();
        }
    }}
    // Detach the sampled effects synchronously while their sources remain in
    // the window. Qt's ListView may retire a delegate on a later polish pass;
    // its holder must outlive that pass rather than destroying the record now.
    function retireVisibleRow(index){
        const holder=visibleRows.get(index).holder;
        holder.retiring=true;
        visibleRows.remove(index);
        holder.retire();
    }
    property bool visibleRowsReady:false
    property string visibleRowsMode:""
    function sameVisibleRow(a,b){
        if(a===b)return true;
        if(!a||!b||selectedMode!=="wifi"||!wifiActions?.displayRows)return false;
        if(a.native&&b.native)return a.native===b.native;
        return !a.native&&!b.native&&a.retained===true&&b.retained===true&&a.name===b.name&&a.security===b.security;
    }
    function sameVisibleRecord(a,b){
        if(a===b)return true;
        // QML var bindings across owner contexts can wrap the same JS
        // descriptor anew. Compare the exact native reference and actual
        // snapshot fields before invalidating a rich row's record bindings.
        return selectedMode==="wifi"&&!!wifiActions?.displayRows
            &&typeof wifiActions.sameDisplayRecord==="function"&&wifiActions.sameDisplayRecord(a,b);
    }
    function syncVisibleRows(){
        if(!visibleRowsReady)return;
        const incoming=projectedRows;
        if(visibleRowsMode!==selectedMode){
            while(visibleRows.count)retireVisibleRow(0);
            visibleRowsMode=selectedMode;
        }
        for(let i=0;i<incoming.length;i++){
            const record=incoming[i];let j=i;
            while(j<visibleRows.count&&!sameVisibleRow(visibleRows.get(j).holder.record,record))j++;
            if(j===visibleRows.count)visibleRows.insert(i,{holder:rowRecordHolder.createObject(root,{record:record,mode:selectedMode})});
            else {if(j!==i)visibleRows.move(j,i,1);const holder=visibleRows.get(i).holder;if(!sameVisibleRecord(holder.record,record))holder.record=record;}
        }
        while(visibleRows.count>incoming.length)retireVisibleRow(visibleRows.count-1);
    }
    onProjectedRowsChanged:syncVisibleRows()
    Component.onCompleted:{visibleRowsReady=true;syncVisibleRows()}

    readonly property string currentLabel:(modes.find(m=>m.id===selectedMode)?.label??"Wi-Fi").toUpperCase()
    readonly property var wifiHeadingObservation:infoMode==="wifi"&&infoRecord?(infoTarget??infoRecord):networkSource.wifiObservedEnabled===true?networkSource.wifiObservedActive:null
    readonly property color wifiHeadingInk:wifiHeadingObservation?.retained===true?Colors.white:wifiHeadingObservation?.connected===true||wifiHeadingObservation===networkSource.wifiObservedActive&&!!wifiHeadingObservation?Colors[ReadPolicy.signalInkName(wifiHeadingObservation.signalStrength)]:wifiHeadingObservation?.known===true?Colors.blue:Colors.white
    readonly property color currentHeadingInk:selectedMode==="wifi"?wifiHeadingInk:selectedMode==="ethernet"?(networkSource.ethernetObservedConnected===true?Colors.cyan:Colors.white):Colors.cyan
    function selectMode(mode){
        if(nativeVpn&&(nativeVpn.busy||!nativeVpn.discard()||nativeVpn.busy))return false;
        if(mode!=="settings"&&!modes.some(entry=>entry.id===mode)||mode==="settings"&&profiles.busy)return false;
        savedProfilesMode=false;creationMode=false;profileContext=null;recentGearType="";clearInfo();selectedMode=mode;actionNotice=mode==="bluetooth"?"":networkSource.connectionEditorNotice??"";return true;
    }
    function toggleForMode(mode){
        if(menuOpen){menuOpen=false;return;}
        selectMode(mode);menuOpen=true;
    }
    function profileIds(row){
        const n=selectedMode==="ethernet"?row?.network:row;
        return [...new Set((n?.nmSettings??[]).map(p=>String(p?.uuid??"")).filter(id=>/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(id)))];
    }
    function canOpenProfile(row){return !!row&&(selectedMode==="bluetooth"?typeof row.address==="string"&&row.address.length>0:profileIds(row).length>0);}
    function contextFor(row){return selectedMode==="bluetooth"?{address:String(row.address).toUpperCase(),title:ReadPolicy.safeObservedName(row.name)}:{ids:profileIds(row),title:ReadPolicy.safeObservedName(row.name)};}
    function targetObserved(row){return !!row&&(selectedMode==="wifi"&&wifiActions?wifiActions.validTarget(row):rows.includes(row));}
    function trashedMatches(target){
        if(selectedMode!=="wifi"||!target)return [];
        const ids=profileIds(target),kind=wifiActions?.securityKey?.(target)??"unknown";
        const key=r=>kind==="open"?r.securityDetails?.wifi?.mode==="none":
            kind==="personal"?r.security==="wpa-psk":kind==="sae"?r.security==="sae":
            kind==="owe"?r.security==="owe":kind==="enterprise"?["wpa-eap","wpa-eap-suite-b-192","ieee8021x"].includes(r.security):
            kind==="legacy"?["none","ieee8021x"].includes(r.security):false;
        // Exact observed UUID or exact textual SSID + security match, only for
        // inventory rows already admitted by the recoverable Trash owner.
        return (profiles.trashedProfiles??[]).filter(r=>r.type==="wifi"&&!r.accessPoint&&(ids.includes(r.id)||dashboardTrashWitnesses.some(w=>w.target===target&&ReadPolicy.exactProfileReceipt(w.row,r))||(r.link?.ssidEditable===true&&r.link.ssid===target.name&&key(r))));
    }
    function burnReviewAvailable(target){return !!target&&targetObserved(target)&&(canOpenProfile(target)||trashedMatches(target).some(r=>r.trashCanBurn===true))&&!profiles.busy&&target.stateChanging!==true&&(wifiActions?.pendingTarget!==target||wifiActions?.needsPassword===true);}
    function trashReviewAvailable(target){return burnReviewAvailable(target)&&canOpenProfile(target)&&(selectedMode!=="wifi"||profileIds(target).some(id=>!(profiles.trashedProfiles??[]).some(r=>r.id===id)));}
    function candidateRows(target,operation){
        const live=ReadPolicy.profileContextMatches(profiles.profiles,selectedMode,contextFor(target)).filter(r=>!r.accessPoint);
        return operation==="burn"?live.concat(trashedMatches(target)):live;
    }
    function exactTrashAssociation(target,row){return profileIds(target).includes(row.id)||dashboardTrashWitnesses.some(w=>w.target===target&&ReadPolicy.exactProfileReceipt(w.row,row));}
    function burnable(row){return !!row&&!row.active&&(!row.trashState||row.trashCanBurn===true);}

    function receiptKey(row){return row?JSON.stringify([row.owner,row.path,row.id,row.version]):""}
    function showProfileReview(){const c=burnContext;if(!c)return;infoRecord=c.record;infoTarget=c.target;infoMode=c.mode;}
    function startBurn(record,target,operation="burn",button=null,immediate=false){
        if(!menuOpen||savedProfilesMode||!(operation==="trash"?trashReviewAvailable(target):burnReviewAvailable(target)))return false;
        if(wifiActions?.needsPassword)wifiActions.cancelPassword();else if(wifiActions?.needsEnterprise)wifiActions.cancelEnterprise();
        clearBurn();burnContext=Object.assign({mode:selectedMode,target:target,record:record,operation:operation,button:button,immediate:immediate===true},contextFor(target));
        burnNotice="READING EXACT SAVED PROFILE…";
        if(!profiles.read(selectedMode)){burnNotice="PROFILE READ REFUSED";actionNotice=burnNotice;clearBurn();return false;}
        return true;
    }
    function armBurnCandidate(){
        const c=burnContext,row=burnCandidate;if(!c||c.operation!=="burn"||!c.button||!burnable(row)||!canConfirmBurn())return false;
        const button=c.button,key=receiptKey(row),direct=c.immediate&&row.trashState&&exactTrashAssociation(c.target,row);button.resolvedKey=key;
        Qt.callLater(()=>{if(burnContext?.button!==button||receiptKey(burnCandidate)!==key||!canConfirmBurn()){button.resolvedKey="";return;}if(!button.armResolvedTarget(key)){button.resolvedKey="";burnNotice="PROFILE ARM REFUSED // REVIEW";actionNotice=burnNotice;}else if(direct)button.activateBurn(true);});
        return true;
    }
    function chooseBurn(profile){
        const exact=burnContext?burnCandidates.find(r=>ReadPolicy.exactProfileReceipt(r,profile)):null;if(!exact)return false;
        if(burnContext.button?.burnArmedState){burnContext.button.resolvedKey="";burnContext.button.cancelBurn();}
        burnContext=Object.assign({},burnContext,{immediate:false});burnCandidate=exact;burnNotice=exact.active?"DISCONNECT ACTIVE PROFILE FIRST":exact.trashState&&!exact.trashCanBurn?"TRASH RECEIPT NOT VERIFIED // REVIEW":burnContext.operation==="trash"?"CLICK RECYCLE AGAIN TO MOVE EXACT PROFILE TO TRASH":"CLICK SAME FLAME AGAIN TO FORGET EXACT PROFILE";
        if(burnable(exact)&&burnContext.operation==="burn")armBurnCandidate();return true;
    }
    function burnButtonPressed(record,target,button,immediate=false){
        // Discovery only. A known exact candidate is armed by the shared
        // BurnButton, whose second deliberate activation owns the token.
        return startBurn(record,target,"burn",button,immediate);
    }
    function trashButtonPressed(record,target){
        if(!burnContext||burnContext.target!==target||burnContext.mode!==selectedMode||burnContext.operation!=="trash")return startBurn(record,target,"trash");
        if(!burnCandidate){burnNotice="CHOOSE EXACT SAVED PROFILE FIRST";return false;}
        if(burnCandidate.active){burnNotice="DISCONNECT ACTIVE PROFILE FIRST";return false;}
        return confirmTrash();
    }
    function canConfirmBurn(){
        const c=burnContext,r=burnCandidate;
        if(!c||!r||!menuOpen||savedProfilesMode||c.mode!==selectedMode||!targetObserved(c.target)||!burnReviewAvailable(c.target)||profiles.outcomeUnknown||r.active===true)return false;
        return candidateRows(c.target,c.operation).some(p=>ReadPolicy.exactProfileReceipt(p,r)&&(c.operation==="burn"?burnable(p):!p.active&&!p.trashState));
    }
    function confirmBurn(button,key,token){
        if(!canConfirmBurn()||burnContext.operation!=="burn"||burnContext.button!==button||receiptKey(burnCandidate)!==key){button.finishBurn(key,token,false,"PROFILE RECEIPT CHANGED // REVIEW");return false;}
        burnedReceipt={id:burnCandidate.id,name:burnCandidate.name,operation:burnCandidate.trashState?"burn-trashed":"burn",button:button,key:key,token:token};burnNotice=burnCandidate.trashState?"BURNING EXACT TRASHED PROFILE…":"FORGETTING EXACT SAVED PROFILE…";
        if(!(burnCandidate.trashState?profiles.burnTrashed(burnCandidate):profiles.remove(burnCandidate))){burnedReceipt=null;button.finishBurn(key,token,false,"PROFILE REMOVAL REFUSED");return false;}
        return true;
    }
    function confirmTrash(){
        if(!canConfirmBurn()||burnContext.operation!=="trash")return false;
        burnedReceipt={id:burnCandidate.id,name:burnCandidate.name,operation:"trash",target:burnContext.target};burnNotice="MOVING EXACT PROFILE TO RECOVERABLE TRASH…";
        if(!profiles.trash(burnCandidate)){burnedReceipt=null;burnNotice="PROFILE TRASH REFUSED // REVIEW";return false;}
        return true;
    }
    Connections{
        target:profiles
        function onSettled(ok,result,action){
            if(action==="read-type"){
                const requested=root.pendingExtraType,epoch=root.pendingExtraEpoch;root.pendingExtraType="";root.pendingExtraEpoch=-1;
                if(!root.menuOpen||!root.extraType)return;
                if(requested!==root.inventoryType||epoch!==root.extraReadEpoch){extraRefreshTimer.restart();return;}
                root.extraReceipt=ok&&result?.type===requested?result:null;
                root.extraReadPhase=root.extraReceipt?"success":"failure";
                root.extraNotice=root.extraReceipt?"READ-ONLY NETWORKMANAGER INVENTORY":"INVENTORY UNAVAILABLE // REFRESH";
                return;
            }
            if(["delete","trash","burn-trashed"].includes(action)&&root.burnedReceipt){
                const old=root.burnedReceipt;root.burnedReceipt=null;
                const exact=ok&&(action!=="trash"?result?.id===old.id:result?.profile?.id===old.id&&result?.profile?.trashState==="TRASHED");
                if(old.button){
                    const presentation=exact?inlineBurnReceipt.capture(old.button):null;
                    if(old.button.finishBurn(old.key,old.token,exact,profiles.notice)&&exact){
                        inlineBurnReceipt.showReceipt(presentation);
                        old.button.resolvedKey="";
                    }
                }
                if(exact&&action==="trash"&&old.target){
                    root.dashboardTrashWitnesses=root.dashboardTrashWitnesses.filter(w=>w.row.id!==old.id).concat([{target:old.target,row:result.profile}]).slice(-64);
                }else if(exact&&action==="burn-trashed")root.dashboardTrashWitnesses=root.dashboardTrashWitnesses.filter(w=>w.row.id!==old.id);
                if(exact){root.actionNotice=(action==="trash"?"SAVED PROFILE IN RECOVERABLE TRASH // ":action==="burn-trashed"?"TRASHED PROFILE BURNED // ":"SAVED PROFILE FORGOTTEN // ")+ReadPolicy.safeObservedName(old.name);root.clearBurn();}
                else if(root.burnContext){root.burnNotice=profiles.notice;root.burnCandidate=null;}
                return;
            }
            if(action!=="list"||!root.burnContext)return;
            const c=root.burnContext;
            if(!ok||c.mode!==root.selectedMode||!root.targetObserved(c.target)){root.burnNotice=ok?"NETWORK NO LONGER OBSERVED":profiles.notice;root.burnCandidates=[];root.burnCandidate=null;return;}
            root.burnCandidates=root.candidateRows(c.target,c.operation);
            root.burnCandidate=root.burnCandidates.length===1?root.burnCandidates[0]:null;
            root.burnNotice=root.burnCandidate?(root.burnCandidate.active?"DISCONNECT ACTIVE PROFILE FIRST":root.burnCandidate.trashState&&!root.burnCandidate.trashCanBurn?"TRASH RECEIPT NOT VERIFIED // REVIEW":c.operation==="trash"?"MOVING EXACT PROFILE TO TRASH":"CLICK SAME FLAME AGAIN TO FORGET EXACT PROFILE"):root.burnCandidates.length?"CHOOSE EXACT SAVED PROFILE":"NO MATCHING SAVED PROFILE";
            if(c.operation==="trash"&&root.burnCandidate&&!root.burnCandidate.active){const reviewed=root.burnCandidate;Qt.callLater(()=>{if(root.burnContext?.operation==="trash"&&root.burnContext?.target===c.target&&ReadPolicy.exactProfileReceipt(root.burnCandidate,reviewed))root.confirmTrash();});}
            else if(c.operation==="burn"&&root.burnable(root.burnCandidate)&&(!root.burnCandidate.trashState||root.exactTrashAssociation(c.target,root.burnCandidate)))root.armBurnCandidate();else {if(c.operation==="burn"){root.burnContext=Object.assign({},c,{immediate:false});if(root.burnCandidate?.trashState)root.burnNotice="CHOOSE EXACT TRASHED PROFILE";}root.showProfileReview();}
        }
    }
    function openProfileContext(row){
        if(!menuOpen||profiles.busy||!canOpenProfile(row))return false;
        clearBurn();profileContext=contextFor(row);
        if(wifiActions?.needsPassword)wifiActions.cancelPassword();else if(wifiActions?.needsEnterprise)wifiActions.cancelEnterprise();else if(wifiActions?.admissionPending?.())wifiActions.cancelAdmission("CONNECTION CANCELED // PROFILE EDITOR OPENED");
        savedProfilesMode=true;return true;
    }
    function manageConnections(){
        if(!menuOpen||selectedMode==="bluetooth")return false;
        editorRequestEpoch=viewEpoch;editorRequestMode=selectedMode;
        if(!networkSource.requestConnectionManager()){editorRequestEpoch=-1;actionNotice=networkSource.connectionEditorNotice??"CONNECTION EDITOR REQUEST REFUSED";return false;}
        actionNotice=networkSource.connectionEditorNotice??"CONNECTION EDITOR REQUESTED";return true;
    }
    function connectionAction(row){
        if(!menuOpen||!row||!(selectedMode==="wifi"&&wifiActions?wifiActions.validTarget(row):rows.includes(row)))return false;
        if(selectedMode==="wifi"){
            if(!networkSource.requestWifiNetwork(row))return false;
            if(wifiActions){actionNotice="";return true;}
        }else if(selectedMode==="bluetooth"){
            if(!adapterFor(row)?.enabled||row.paired!==true||row.blocked===true||row.pairing===true)return false;
            const method=row.connected===true?"disconnect":"connect";
            if(typeof row[method]!=="function")return false;
            row[method]();
        }else return false;
        actionNotice="REQUESTED // WAITING FOR DEVICE STATE";return true;
    }
    // Use Finance's actual presentation ladder and physical frame insets,
    // without importing its data, placement owner or keyboard authority.
    property string chassisLevel:"compact"
    property int customSizeTick:-1
    readonly property var sizeTicks:[0,25,50,75,100]
    readonly property int sizeTick:customSizeTick>=0?customSizeTick:sizeTicks[Math.max(0,FinanceChassisPolicy.financeLevels.indexOf(chassisLevel))]
    readonly property int gutter:12
    readonly property int frameTopInset:9
    readonly property int bottomScreenGap:8
    function chassisForLevel(level){
        return FinanceChassisPolicy.frame(level,screen?.width??456,availableHeight,gutter,frameTopInset,bottomScreenGap,"finance");
    }
    readonly property var sizeStops:["CMPCT","EXP","TALL","LARGE","FULL"].map((label,index)=>{
        const size=chassisForLevel(FinanceChassisPolicy.financeLevels[index]);
        return {tick:sizeTicks[index],label:label,width:size.width,height:size.height};
    })
    readonly property var chassisFrame:(customSizeTick>=0?ResizeCurve.sample(customSizeTick,sizeStops):null)||chassisForLevel(chassisLevel)
    readonly property int frameWidth:chassisFrame.width
    readonly property int frameHeight:chassisFrame.height
    function requestChassisLevel(level){
        if(!menuOpen||!placement.ready||placement.dimensionLocked||!FinanceChassisPolicy.financeLevels.includes(level)
                ||(level===chassisLevel&&customSizeTick<0))return false;
        chassisLevel=level;customSizeTick=-1;return true;
    }
    function requestSizeTick(tick){
        if(!menuOpen||!placement.ready||placement.dimensionLocked||!ResizeCurve.validTick(tick)||tick===sizeTick)return false;
        const index=sizeTicks.indexOf(tick);
        if(index>=0)return requestChassisLevel(FinanceChassisPolicy.financeLevels[index]);
        chassisLevel=tick>75?"large":tick>50?"tall":tick>25?"expanded":"compact";
        customSizeTick=tick;return true;
    }
    implicitWidth:Math.min(screen?.width??456,frameWidth+gutter*2)
    implicitHeight:Math.min(availableHeight,frameHeight+frameTopInset+bottomScreenGap)
    ManagedTopLeftPlacement {
        id:placement
        widgetId:"network";geometryStore:root.geometryStore;outputScreen:root.screen;open:root.menuOpen
        movable:root.chassisLevel!=="fullscreen"
        footprint:({width:root.implicitWidth,height:root.implicitHeight})
        usableArea:root.screen?({x:0,y:0,width:root.screen.width,height:root.availableHeight}):null
        useDockAnchor:root.chassisLevel!=="fullscreen";launcherOutput:root.launcherOutput;launcherFace:root.launcherFace
        defaultOrigin:Qt.point(root.chassisLevel==="fullscreen"?0:Math.max(0,(root.screen?.width??456)-root.implicitWidth-root.gutter),0)
        allowedLevels:FinanceChassisPolicy.financeLevels
        storedLevel:root.customSizeTick<0?root.chassisLevel:""
        // Earlier Network records used a fixed size. Retain their independent
        // requested position and locks; interpret their old fixed size as
        // Finance Compact until an explicit canonical preset save.
        restoreLevel:level=>{if(level!=="fixed"&&!FinanceChassisPolicy.financeLevels.includes(level))return false;root.chassisLevel=level==="fixed"?"compact":level;root.customSizeTick=-1;return true;}
    }
    anchors{top:true;right:true}
    margins {
        top:placement.top
        right:Math.max(0,(root.screen?.width??1920)-root.implicitWidth-placement.left)
    }
    exclusiveZone:0
    color:"transparent";surfaceFormat.opaque:false
    visible:true;focusable:menuOpen&&!vpnEditor.busy
    // Yield the layer only after the real provider dialog maps. Until then
    // Network remains visibly in place with a cancellable launch status.
    WlrLayershell.layer:vpnEditor.busy&&vpnEditor.editorReady?WlrLayer.Bottom:WlrLayer.Top
    WlrLayershell.keyboardFocus:menuOpen&&!vpnEditor.busy?WlrKeyboardFocus.OnDemand:WlrKeyboardFocus.None
    mask:Region{
        x:vpnOpeningOverlay.visible?vpnOpeningOverlay.x:frame.x
        y:vpnOpeningOverlay.visible?vpnOpeningOverlay.y:frame.y
        width:menuOpen?(vpnOpeningOverlay.visible?vpnOpeningOverlay.width:vpnEditor.busy?0:frame.width):0
        height:menuOpen?(vpnOpeningOverlay.visible?vpnOpeningOverlay.height:vpnEditor.busy?0:frame.height):0
    }
    // Syntagma: Tab main modes, Shift/Ctrl horizontal submodes,
    // bare arrows/HJKL content. This is window-local and never steals
    // native text, selector, drag or contextual-menu ownership.
    property var keyboardBody:null
    readonly property bool standardNavigationAvailable:menuOpen&&!vpnEditor.busy&&!nativeVpn.activeForm&&!frame.managedContextualMenuOpen&&!frame.managedManagementOpen
        && !!keyboardBody && !!frame.Window.window?.activeFocusItem
        && !MenuFocus.protectedFocus(frame.Window.window.activeFocusItem)
        && !wifiActions?.needsPassword && !wifiActions?.needsEnterprise
    // Window-local shortcuts claim Tab before generic Qt focus traversal.
    Shortcut{sequence:"Tab";context:Qt.WindowShortcut;enabled:root.standardNavigationAvailable;onActivated:root.keyboardBody.cycleMain(1)}
    Shortcut{sequence:"Shift+Tab";context:Qt.WindowShortcut;enabled:root.standardNavigationAvailable;onActivated:root.keyboardBody.cycleMain(-1)}
    function handleStandardKey(key,modifiers){
        if(!standardNavigationAvailable)return false;
        if(key===Qt.Key_Backtab&&(modifiers===Qt.NoModifier||modifiers===Qt.ShiftModifier)||key===Qt.Key_Tab&&modifiers===Qt.ShiftModifier){keyboardBody.cycleMain(-1);return true;}
        if(key===Qt.Key_Tab&&modifiers===Qt.NoModifier){keyboardBody.cycleMain(1);return true;}
        if(key===Qt.Key_Left||key===Qt.Key_Right){
            if(modifiers===Qt.ShiftModifier&&keyboardBody.topTabs){keyboardBody.cycleSub(key===Qt.Key_Left?-1:1,true);return true;}
            if(modifiers===Qt.ControlModifier&&keyboardBody.bottomTabs){keyboardBody.cycleSub(key===Qt.Key_Left?-1:1,false);return true;}
        }
        if(modifiers!==Qt.NoModifier)return false;
        if((key===Qt.Key_Return||key===Qt.Key_Enter)&&keyboardBody.canActivate){keyboardBody.activateCursor();return true;}
        const direction=Spatial.directionForKey(key);
        if(direction&&keyboardBody.canMove){keyboardBody.moveKey(direction[0],direction[1]);return true;}
        return false;
    }
    Rectangle{
        id:vpnOpeningOverlay;objectName:"networkVpnOpeningOverlay"
        visible:root.menuOpen&&vpnEditor.busy&&!vpnEditor.editorReady
        anchors.centerIn:frame;width:Math.min(300,Math.max(1,frame.width-24));height:openingColumn.implicitHeight+20
        z:2000;color:Colors.black;border.color:Colors.orange;border.width:1
        Column{
            id:openingColumn;anchors.left:parent.left;anchors.right:parent.right;anchors.top:parent.top;anchors.margins:10;spacing:6
            NetworkHashText{width:parent.width;text:vpnEditor.status;color:Colors.orange;font.pixelSize:11;wrapMode:Text.Wrap}
            NetworkHashText{width:parent.width;text:"NO CONNECTION ACTIVATION REQUESTED";color:Colors.cyan;font.pixelSize:9;wrapMode:Text.Wrap}
            CancelButton{objectName:"networkVpnCancelOpening";width:parent.width;height:28;label:"CANCEL OPENING";interactive:vpnEditor.canCancelOpening;opacity:interactive?1:.45;onTriggered:vpnEditor.cancelOpening()}
        }
    }
    WindowPanelFrame{
        id:frame;objectName:"networkWindowFrame"
        anchors.fill:parent;anchors.margins:root.gutter
        anchors.topMargin:root.frameTopInset;anchors.bottomMargin:root.bottomScreenGap
        visible:root.menuOpen;enabled:!vpnEditor.busy;focus:root.menuOpen&&!vpnEditor.busy
        fillColor:Colors.black;fillOpacity:.96;borderColor:Colors.cyan
        managed:true;widgetName:"NETWORK";widgetHeading:"NETWORK // "+root.currentLabel
        managedHeadingColor:root.currentHeadingInk
        // In Wi-Fi, the actual signal tier supplies ONE canonical hash glow
        // for the whole title. White punctuation is face ink only; other
        // network modes retain their previously independent cyan notation.
        managedHeadingPunctuationGlowColor:root.selectedMode==="wifi"?"transparent":Colors.cyan
        managedHeadingTextFormatter:title=>root.selectedMode==="wifi"?title.replace(/[#\/-]+/g,p=>'<font color="#ffffff">'+p+'</font>'):title.replace("//",'<font color="#ffffff">//</font>')
        managedDividerColor:Colors.magenta
        soulExplanation:"Wi-Fi, Ethernet, Bluetooth and read-only additional bearer inventories. Actions are explicit and scoped to the currently observed device."
        prismExplanation:"Cyan identifies connection information; green identifies actual connected state. A missing receipt is unavailable, not a verified disconnection."
        reloadSupported:false
        geometryReady:placement.ready
        positionSupported:placement.movable
        geometryOutputName:root.screen?root.screen.name:""
        geometryOutput:placement.output;geometryArea:placement.usableArea;geometryFootprint:placement.footprint
        managedTitlePosition:placement.titleMargins;managedTitleDragObjectName:"networkPositionDrag"
        managedTitleDragSubmit:(operation,args)=>placement.submit(operation,args)
        positionCustom:placement.custom;positionReadout:placement.custom?"CUSTOM":"DOCK DEFAULT"
        lockSupported:true;positionLocked:placement.positionLocked;dimensionLocked:placement.dimensionLocked
        onManagedPositionRequested:(output,x,y)=>placement.request(output,x,y)
        onManagedPositionResetRequested:placement.reset()
        onManagedLocksRequested:(position,dimensions)=>placement.locks(position,dimensions)
        persistenceSupported:!!root.geometryStore;persistenceAvailable:placement.saveAvailable
        persistenceDeferred:placement.deferred;persistenceReadout:placement.readout
        onManagedGeometrySaveRequested:replace=>placement.save(replace)
        currentSize:root.chassisLevel
        sizeOptions:FinanceChassisPolicy.financeLevels.map(level=>({id:level,label:level==="fullscreen"?"FULL":level.toUpperCase()}))
        tesseractResizeParent:true;tesseractResizeProgress:root.sizeTick;tesseractResizeStops:root.sizeStops
        onManagedResizeProgressRequested:tick=>root.requestSizeTick(tick)
        onManagedSizeRequested:level=>root.requestChassisLevel(level)
        onManagedCloseRequested:root.menuOpen=false
        Keys.onPressed:event=>{if(root.handleStandardKey(event.key,event.modifiers))event.accepted=true}
        Keys.onEscapePressed:event=>{if(nativeVpn.activeForm){nativeVpn.discard();event.accepted=true;return;}if(root.wifiActions?.needsPassword)root.wifiActions.cancelPassword();else if(root.wifiActions?.needsEnterprise)root.wifiActions.cancelEnterprise();else if(root.savedProfilesMode&&!profiles.busy){root.savedProfilesMode=false;root.creationMode=false;if(root.lastUsedMode){root.profileContext=null;root.recentGearType="";extraRefreshTimer.restart();}}else if(!frame.dismissMenus())root.menuOpen=false;event.accepted=true;}
        managedBody:Component{
            Row{
                id:keyboardBody;objectName:"networkKeyboardBody"
                anchors.fill:parent;spacing:7
                Component.onCompleted:root.keyboardBody=keyboardBody
                Component.onDestruction:if(root.keyboardBody===keyboardBody)root.keyboardBody=null
                property string zone:"content"
                property string railCursor:""
                property int deviceCursor:-1
                property var deviceCursorHolder:null
                property int extraCursor:-1
                readonly property bool topTabs:root.lastUsedMode&&!root.savedProfilesMode||!!savedPaneLoader.item?.navigationTabs
                readonly property bool bottomTabs:false // Network currently has no bottom submode rail.
                readonly property bool canMove:zone==="rail"||devices.visible||extraView.visible||!!savedPaneLoader.item?.navigationList
                readonly property bool canActivate:zone==="rail"&&!!railCursor||devices.visible&&deviceCursor>=0||extraView.visible&&extraCursor>=0||!!savedPaneLoader.item?.navigationSelection
                function resetCursor(){zone="content";railCursor="";deviceCursor=-1;deviceCursorHolder=null;extraCursor=-1;frame.forceActiveFocus();}
                Connections{target:root;function onSelectedModeChanged(){keyboardBody.resetCursor()}function onSavedProfilesModeChanged(){keyboardBody.resetCursor()}function onMemoryTabChanged(){keyboardBody.extraCursor=-1;}}
                function actualRail(){return [{id:"last-used",kind:"mode",item:memoryButton}].concat(root.railRows.map((row,i)=>({id:row.id,kind:row.kind,item:railRepeater.itemAt(i)?.item})),[{id:"settings",kind:"mode",item:settingsButton}]).filter(r=>r.item?.visible);}
                function cycleMain(delta){
                    const rows=actualRail().filter(r=>r.kind==="mode"),i=rows.findIndex(r=>r.id===root.selectedMode);
                    if(!rows.length)return;
                    const r=rows[(Math.max(0,i)+delta+rows.length)%rows.length];
                    if(root.selectMode(r.id)){resetCursor();if(r.id!=="last-used"&&r.id!=="settings")modeRailView.reveal(r.item);}
                }
                function cycleSub(delta,top){
                    if(!top)return;
                    if(savedPaneLoader.item?.navigationTabs){savedPaneLoader.item.cycleNavigationTab(delta);return;}
                    if(root.lastUsedMode&&!root.savedProfilesMode)root.setMemoryTab(root.memoryTab==="history"?"favorites":"history");
                }
                function findNamed(node,name){if(!node)return null;if(node.objectName===name&&node.visible)return node;for(const child of node.children??[]){const item=findNamed(child,name);if(item)return item;}return null;}
                function focusRail(id){
                    const r=actualRail().find(row=>row.id===id);if(!r)return false;
                    zone="rail";railCursor=id;deviceCursor=-1;deviceCursorHolder=null;extraCursor=-1;
                    if(id!=="last-used"&&id!=="settings")modeRailView.reveal(r.item);
                    r.item.forceActiveFocus();return true;
                }
                function resolveDeviceCursor(){
                    if(!deviceCursorHolder)return -1;
                    for(let i=0;i<visibleRows.count;i++)if(visibleRows.get(i).holder===deviceCursorHolder&&!deviceCursorHolder.retiring)return i;
                    deviceCursor=-1;deviceCursorHolder=null;return -1;
                }
                function focusDevice(index){
                    if(!devices.visible||!devices.count)return;
                    zone="content";deviceCursor=Math.max(0,Math.min(devices.count-1,index));
                    frame.forceActiveFocus();devices.currentIndex=deviceCursor;devices.positionViewAtIndex(deviceCursor,ListView.Contain);
                    const receipt=visibleRows.get(deviceCursor)?.holder;deviceCursorHolder=receipt;
                    Qt.callLater(()=>{if(zone!=="content"||!devices.visible||deviceCursor<0||deviceCursor>=visibleRows.count||visibleRows.get(deviceCursor)?.holder!==receipt||receipt?.retiring)return;
                        devices.itemAtIndex(deviceCursor)?.keyboardFace?.forceActiveFocus();});
                }
                function focusExtra(index){
                    const rows=root.displayExtraProfiles;if(!extraView.visible||!rows.length)return;
                    zone="content";extraCursor=Math.max(0,Math.min(rows.length-1,index));
                    const item=findNamed(extraView,"networkExtraProfile_"+extraCursor);if(!item)return;
                    const y=item.mapToItem(extraView.contentItem,0,0).y;
                    extraView.contentY=Math.max(0,Math.min(Math.max(0,extraView.contentHeight-extraView.height),y<extraView.contentY?y:y+item.height>extraView.contentY+extraView.height?y+item.height-extraView.height:extraView.contentY));
                    frame.forceActiveFocus();
                }
                function moveKey(dx,dy){
                    if(zone==="rail"){
                        if(dx>0){zone="content";railCursor="";frame.forceActiveFocus();if(devices.visible)focusDevice(0);else if(extraView.visible)focusExtra(0);else savedPaneLoader.item?.moveNavigationList(1);return;}
                        if(dx<0){const r=actualRail().find(x=>x.id===railCursor&&x.kind==="folder");if(r?.item.expanded)root.toggleRailFolder(r.id,false);return;}
                        const rows=actualRail(),i=rows.findIndex(r=>r.id===railCursor);if(rows.length)focusRail(rows[Math.max(0,Math.min(rows.length-1,i+dy))].id);return;
                    }
                    if(dx<0){focusRail(root.selectedMode);return;}
                    if(devices.visible&&dy!==0){const i=resolveDeviceCursor();focusDevice(i<0?(dy<0?devices.count-1:0):i+dy);return;}
                    if(extraView.visible&&dy!==0){focusExtra(extraCursor<0?(dy<0?root.displayExtraProfiles.length-1:0):extraCursor+dy);return;}
                    if(savedPaneLoader.item?.navigationList&&dy!==0)savedPaneLoader.item.moveNavigationList(dy);
                }
                function activateCursor(){
                    if(zone==="rail"){
                        const r=actualRail().find(x=>x.id===railCursor);if(!r)return;
                        if(r.kind==="folder"){root.toggleRailFolder(r.id,!r.item.expanded);Qt.callLater(()=>focusRail(r.id));}
                        else if(root.selectMode(r.id))resetCursor();return;
                    }
                    if(devices.visible&&deviceCursor>=0&&deviceCursor<devices.count){
                        const i=resolveDeviceCursor(),item=i>=0?devices.itemAtIndex(i):null;if(item&&!item.retiring&&item.holder===deviceCursorHolder&&item.keyboardFace?.activeFocus)root.selectObservation(item.modelData,item.target);return;
                    }
                    if(extraView.visible&&extraCursor>=0){
                        const row=root.displayExtraProfiles[extraCursor];if(row&&!root.vpnMode&&!String(row.modeId??"").startsWith("vpn-")&&root.canEditExtraProfile(row))root.openExtraProfile(row);return;
                    }
                    savedPaneLoader.item?.activateNavigationList();
                }

                Item{
                    id:modeRail;objectName:"networkModeRail"
                    width:Math.max(72,Math.min(110,parent.width*.22))+(modeScroll.visible?modeScroll.reservedExtent:0);height:parent.height
                    TypeMode{id:memoryButton;modelData:({id:"last-used",label:"Memory"});scrollMember:false;anchors.top:parent.top;width:modeRailView.width}
                    Flickable{
                        id:modeRailView;objectName:"networkModeRailView";anchors{left:parent.left;right:parent.right;top:memoryButton.bottom;bottom:settingsButton.top;topMargin:4;bottomMargin:4}
                        anchors.rightMargin:modeScroll.visible?modeScroll.reservedExtent:0
                        contentWidth:width;contentHeight:modeRailContent.implicitHeight;clip:true
                        boundsBehavior:Flickable.StopAtBounds
                        property string dragMode:""
                        property string suppressMode:""
                        property var dragDocument:null
                        property point dragPoint:Qt.point(-1,-1)
                        property var dropTarget:null
                        function targetAt(point){
                            if(point.x<0||point.x>width||point.y<0||point.y>height)return null;
                            const y=mapToItem(contentItem,point.x,point.y).y;
                            for(let i=0;i<railRepeater.count;i++){
                                const item=railRepeater.itemAt(i);if(!item||y<item.y-2||y>item.y+item.height+2)continue;
                                const r=item.modelData;if(r.kind==="folder")return {rowId:r.id,folderId:r.id,anchor:"",side:"append"};
                                const id=r.id==="hotspot"?"wifi":r.id;
                                if(id===dragMode||!RailPolicy.IDS.includes(id))return null;
                                const folder=RailPolicy.folderFor(railPrefs.document,id);if(!folder)return null;
                                return {rowId:r.id,folderId:folder,anchor:id,side:r.id==="hotspot"||y>=item.y+item.height/2?"after":"before"};
                            }
                            return null;
                        }
                        function beginDrag(id,point){if(!root.menuOpen||!railPrefs.writable||!RailPolicy.IDS.includes(id))return;dragMode=id;suppressMode=id;dragDocument=railPrefs.document;updateDrag(point);}
                        function updateDrag(point){if(!dragMode)return;dragPoint=point;dropTarget=targetAt(point);}
                        function cancelDrag(){const id=dragMode;dragMode="";dragDocument=null;dropTarget=null;dragPoint=Qt.point(-1,-1);if(id)suppressClear.restart();}
                        function finishDrag(point){
                            if(!dragMode)return;const id=dragMode,target=targetAt(point),doc=dragDocument,from=RailPolicy.folderFor(doc,id);cancelDrag();
                            if(!target||doc!==railPrefs.document||!root.menuOpen||!railPrefs.writable)return;
                            railPrefs.edit("drop-mode",from,id,{folderId:target.folderId,anchor:target.anchor,side:target.side});
                        }
                        Timer{id:suppressClear;interval:0;repeat:false;onTriggered:if(!modeRailView.dragMode)modeRailView.suppressMode=""}
                        Timer{interval:45;repeat:true;running:!!modeRailView.dragMode;onTriggered:{
                            const p=modeRailView.dragPoint;if(p.x<0||p.x>modeRailView.width||p.y<0||p.y>modeRailView.height)return;
                            const delta=p.y<24?-14:p.y>modeRailView.height-24?14:0;
                            if(delta){modeRailView.contentY=Math.max(0,Math.min(Math.max(0,modeRailView.contentHeight-modeRailView.height),modeRailView.contentY+delta));modeRailView.updateDrag(p);}
                        }}
                        function reveal(button){
                            const y=button.mapToItem(contentItem,0,0).y;
                            if(y<contentY)contentY=y;
                            else if(y+button.height>contentY+height)contentY=Math.min(Math.max(0,contentHeight-height),y+button.height-height);
                        }
                    Column{
                    id:modeRailContent;width:modeRailView.width;spacing:4
                    Repeater{id:railRepeater
                        model:root.railRows
                        Loader{
                            id:railRow
                            required property var modelData
                            width:parent.width
                            sourceComponent:modelData.kind==="folder"?folderDelegate:modeDelegate
                            Rectangle{anchors.fill:parent;visible:modeRailView.dropTarget?.rowId===railRow.modelData.id&&railRow.modelData.kind==="folder";color:"transparent";border.width:2;border.color:Colors.magenta;z:20}
                            Rectangle{anchors{left:parent.left;right:parent.right;top:modeRailView.dropTarget?.side==="before"?parent.top:undefined;bottom:modeRailView.dropTarget?.side==="after"?parent.bottom:undefined}height:3;color:Colors.magenta;visible:modeRailView.dropTarget?.rowId===railRow.modelData.id&&railRow.modelData.kind==="mode";z:20}
                            Component{id:folderDelegate;RailFolderButton{id:folderButton;
                                objectName:"networkFolder_"+railRow.modelData.id;folderTitle:railRow.modelData.label;expanded:railRow.modelData.expanded
                                height:34;networkHash:true;interactive:railPrefs.writable;activeFocusOnTab:true
                                Accessible.name:folderTitle+(expanded?", expanded":", collapsed")
                                onTriggered:root.toggleRailFolder(railRow.modelData.id,!expanded)
                                onWheel:event=>modeScroll.handleWheel(event)
                                onActiveFocusChanged:if(activeFocus)modeRailView.reveal(folderButton)
                                Keys.onReturnPressed:event=>{if(root.handleStandardKey(event.key,event.modifiers))event.accepted=true;else root.toggleRailFolder(railRow.modelData.id,!expanded)}
                                Keys.onSpacePressed:root.toggleRailFolder(railRow.modelData.id,!expanded)
                            }}
                            Component{id:modeDelegate;TypeMode{modelData:railRow.modelData}}
                        }
                    }
                    NetworkVpnImportAction {
                        width: parent.width
                        available: root.menuOpen && !profiles.busy && !vpnEditor.busy
                        onBusyChanged:root.vpnImportBusy=busy
                        Component.onDestruction:root.vpnImportBusy=false
                        onSaved: if(root.extraType && !root.savedProfilesMode)extraRefreshTimer.restart()
                    }
                    }
                    }
                    TypeMode{id:settingsButton;modelData:({id:"settings",label:"Settings"});scrollMember:false;anchors.bottom:parent.bottom;width:modeRailView.width;height:36;interactive:!profiles.busy}
                    component TypeMode:ModeButton{
                            required property var modelData
                            property bool scrollMember:true
                            objectName:"networkMode_"+modelData.id
                            width:parent.width;height:longVpn?Math.max(36,typeLabel.contentHeight+8):36
                            id:typeMode
                            readonly property bool longVpn:modelData.id.startsWith("vpn-")
                            readonly property bool blueRadio:modelData.id==="bluetooth"||modelData.id==="hotspot"
                            idlePrimaryColor:blueRadio?Colors.blue:Colors.cyan
                            customArtwork:true;labelText:modelData.label;labelFontSize:10;bordered:true
                            settingsArtwork:modelData.id==="settings"
                            // TextHashGlow's DropShadow includes the crisp sampled image.
                            // The type glyph already paints itself; use one local RGB blur
                            // under it, never a second detached copy above the live artwork.
                            primaryGlowEnabled:false
                            labelGlowEnabled:false
                            selected:root.selectedMode===modelData.id
                            heldHoverPaint:modeDrag.held&&modeRailView.dragMode===modelData.id
                            Column{
                                anchors.centerIn:parent;spacing:0;width:Math.max(0,parent.width-6)
                                Item{
                                    width:Math.min(36,parent.width);anchors.horizontalCenter:parent.horizontalCenter
                                    visible:typeIcon.sourceComponent!==null;height:visible?19:0
                                    Loader{
                                        id:typeIcon;objectName:"networkTypeGlyph_"+typeMode.modelData.id
                                        anchors.fill:parent
                                        sourceComponent:typeMode.modelData.id==="bluetooth"||typeMode.modelData.id==="hotspot"?btGlyph:typeMode.modelData.id==="wifi"?wifiGlyph:typeMode.modelData.id==="ethernet"?ethernetGlyph:typeMode.modelData.id==="settings"?settingsGlyph:null
                                    }
                                    // The radio mask is hidden and paints the same exact geometry
                                    // with one semantic halo ink; the live artwork remains single.
                                    Loader {
                                        id:radioMask;objectName:"networkTypeGlyphMask_"+typeMode.modelData.id
                                        anchors.fill:typeIcon;visible:false
                                        sourceComponent:typeMode.blueRadio?btMask:typeMode.modelData.id==="wifi"?wifiMask:null
                                    }
                                    SafeGaussianBlur{
                                        objectName:"networkTypeGlyphHash_"+typeMode.modelData.id
                                        anchors.fill:typeIcon;safeSource:radioMask.item?radioMask:typeIcon;z:-1
                                        requestedVisible:!!typeIcon.item&&typeIcon.visible&&root.menuOpen&&typeMode.modelData.id!=="settings"
                                        radius:VisualLanguage.textHashRadius;samples:VisualLanguage.textHashSamples
                                        opacity:VisualLanguage.textHashOpacity*(typeMode.pressed?.65:typeMode.selected?1:typeMode.hovered?.9:.7)
                                        transparentBorder:true
                                    }
                                }
                                Item{
                                    width:parent.width
                                    height:typeMode.longVpn?typeLabel.contentHeight:13
                                    anchors.horizontalCenter:parent.horizontalCenter
                                    GohuText{
                                        id:typeLabel;objectName:"networkTypeLabel_"+typeMode.modelData.id
                                        anchors.fill:parent;wrapMode:typeMode.longVpn?Text.Wrap:Text.NoWrap;elide:typeMode.longVpn?Text.ElideNone:Text.ElideRight;horizontalAlignment:Text.AlignHCenter
                                        text:typeMode.labelText;font.pixelSize:10;color:typeMode.modelData.id==="settings"?Colors.white:typeMode.labelColor
                                    }
                                    // Same single-source rule as the glyph. The live text
                                    // owns the crisp face; this sibling contributes blur only.
                                    TextHashInkMask{
                                        objectName:"networkTypeLabelHash_"+typeMode.modelData.id
                                        anchors.fill:typeLabel;glyph:typeLabel;z:-1
                                        glowActive:root.menuOpen&&typeLabel.visible&&!typeMode.pressed
                                        markup:typeLabel.text;ink:typeMode.primaryGlowColor
                                    }
                                }
                            }
                            Component{id:settingsGlyph;SettingsControlArtwork{activeInk:typeMode.selected;hoverInk:typeMode.hovered;anchors.fill:parent}}
                            Component{id:btGlyph;NetworkBluetoothGlyph{hotspot:typeMode.modelData.id==="hotspot";font.pixelSize:15;horizontalAlignment:Text.AlignHCenter;verticalAlignment:Text.AlignVCenter;coreInk:typeMode.pressed||typeMode.selected||typeMode.hovered?typeMode.primaryColor:Colors.blue;color:typeMode.pressed||typeMode.selected||typeMode.hovered?typeMode.primaryColor:Colors.white}}
                            Component{id:btMask;NetworkBluetoothGlyph{hotspot:typeMode.modelData.id==="hotspot";font.pixelSize:15;horizontalAlignment:Text.AlignHCenter;verticalAlignment:Text.AlignVCenter;coreInk:typeMode.primaryGlowColor;innerWaveInk:typeMode.primaryGlowColor;color:typeMode.primaryGlowColor}}
                            Component{id:wifiMask;NetworkSatelliteIcon{stateName:"medium";slotSize:19;glyphSize:13;coreGlyphSize:15;overrideInk:true;foregroundOverride:typeMode.primaryGlowColor}}
                            Component{id:wifiGlyph;NetworkSatelliteIcon{whiteWaves:true;stateName:"medium";slotSize:19;glyphSize:13;coreGlyphSize:15;overrideInk:typeMode.pressed||typeMode.selected||typeMode.hovered;foregroundOverride:typeMode.primaryColor}}
                            // Type artwork is illustrative, never claims live carrier.
                            Component{id:ethernetGlyph;NetworkEthernetWave{connected:true;animate:root.menuOpen;ink:typeMode.primaryColor}}
                            activeFocusOnTab:true;keyboardActive:activeFocus;keyboardSelected:activeFocus&&selected
                            RailDragGesture{
                                id:modeDrag
                                enabled:typeMode.scrollMember&&railPrefs.writable&&RailPolicy.IDS.includes(typeMode.modelData.id)
                                onBegan:point=>modeRailView.beginDrag(typeMode.modelData.id,typeMode.mapToItem(modeRailView,point.x,point.y))
                                onMoved:point=>modeRailView.updateDrag(typeMode.mapToItem(modeRailView,point.x,point.y))
                                onDropped:point=>modeRailView.finishDrag(typeMode.mapToItem(modeRailView,point.x,point.y))
                                onAborted:modeRailView.cancelDrag()
                            }
                            Accessible.name:modelData.label
                            Controls.ToolTip.visible: hovered && typeLabel.truncated
                            Controls.ToolTip.delay:500;Controls.ToolTip.text:labelText
                            onTriggered:if(modeRailView.suppressMode!==modelData.id&&!modeRailView.dragMode)root.selectMode(modelData.id)
                            onWheel:event=>modeScroll.handleWheel(event)
                            onActiveFocusChanged:if(activeFocus&&scrollMember)modeRailView.reveal(typeMode)
                            Keys.onReturnPressed:if(!modeRailView.dragMode)root.selectMode(modelData.id)
                            Keys.onSpacePressed:if(!modeRailView.dragMode)root.selectMode(modelData.id)
                        }
                    NeonScrollBar{id:modeScroll;objectName:"networkModeRailScrollbar";flickable:modeRailView;geometryHost:modeRail;rightInset:Math.round(edgeInset/2);visible:modeRailView.contentHeight>modeRailView.height}
                }
                Rectangle{width:1;height:parent.height;color:Colors.rose}
                Item{
                    id:detail
                    width:Math.max(0,parent.width-modeRail.width-15);height:parent.height
                    Column{
                        id:summary;visible:!root.settingsMode;anchors.left:parent.left;anchors.right:parent.right;anchors.top:parent.top;spacing:4
                        NetworkHashText{
                            objectName:"networkModeHeading";width:parent.width;font.pixelSize:15;color:root.selectedMode==="wifi"?root.currentHeadingInk:Colors.cyan
                            notationGlowColor:root.selectedMode==="wifi"?(root.currentHeadingInk===Colors.white?Colors.cyan:root.currentHeadingInk):"transparent"
                            text:root.currentLabel;hyphenNotation:root.selectedMode==="wifi";elide:Text.ElideRight
                        }
                        NetworkHashText{
                            objectName:"networkModeStatus";literalValues:[root.networkSource.wifiObservedActive?ReadPolicy.safeObservedName(root.networkSource.wifiObservedActive.name,"UNKNOWN"):"",root.networkSource.ethernetObservedName??""].concat(root.bluetoothAdapters.map(a=>ReadPolicy.safeObservedName(a.name,"BLUETOOTH")));width:parent.width;font.pixelSize:11;color:Colors.white;textFormat:Text.PlainText
                            text:root.favoritesMode?root.displayExtraProfiles.length+" NETWORK FAVORITE(S)":root.hotspotMode?"WI-FI ACCESS POINT // SHARED IPv4":root.extraType?(root.extraReceipt?((root.vpnMode||root.lastUsedMode?"":root.extraReceipt.devices.length+" DEVICE(S) // ")+root.extraReceipt.savedProfiles.length+" SAVED PROFILE(S)"):(root.extraNotice||"INVENTORY NOT LOADED")):root.selectedMode==="wifi"?
                                (root.networkSource.networkObserverAvailable===false?"NETWORK OBSERVER UNAVAILABLE":!root.networkSource.wifiObservedDevice?"NO WI-FI ADAPTER OBSERVED":root.networkSource.wifiHardwareEnabled===false?"WI-FI HARDWARE BLOCKED":!root.networkSource.wifiObservedEnabled?"WI-FI DISABLED":root.networkSource.wifiObservedActive?"CONNECTED // "+ReadPolicy.safeObservedName(root.networkSource.wifiObservedActive.name,"UNKNOWN"):"NO ACTIVE WI-FI NETWORK"):
                                root.selectedMode==="ethernet"?
                                (root.networkSource.ethernetSampleKnown?(root.networkSource.ethernetObservedName?root.networkSource.ethernetObservedName+" // "+(root.networkSource.ethernetCarrierKnown===true?ReadPolicy.wiredStatus({hasLink:root.networkSource.ethernetObservedCarrier,connected:root.networkSource.ethernetObservedConnected}):(root.networkSource.ethernetObservedConnected?"LINK UP":"LINK DOWN")):"NO WIRED INTERFACE OBSERVED"):"WIRED LINK SAMPLE UNAVAILABLE"):
                                (!root.bluetoothAdapters.length?"NO BLUETOOTH ADAPTER OBSERVED":root.bluetoothAdapters.map(a=>ReadPolicy.safeObservedName(a.name,"BLUETOOTH")+" // "+(a.enabled?"ENABLED":"DISABLED")).join(" | "))
                            elide:Text.ElideRight
                        }
                        NetworkHashText{
                            objectName:"networkModeLinkReadout";width:parent.width;font.pixelSize:10;color:Colors.cyan;speedNotation:root.selectedMode==="wifi"
                            text:root.favoritesMode?"LOCAL FAVORITES // NO AUTOMATIC CONNECT":root.hotspotMode?"SAVE INACTIVE // START EXPLICITLY":root.extraType?(root.lastUsedMode?"ACTUAL LAST ACTIVATION // NO AUTOMATIC CONNECT":root.extraProfileEditable||root.vpnMode?"SAVED PROFILE EDITING // NO LINK ACTIVATION":"READ-ONLY // NO CONNECT OR PROFILE EDIT"):root.selectedMode==="wifi"?"RX LINK "+ReadPolicy.speedLabel(root.networkSource.observedWifiLinkMbps,!!root.networkSource.wifiObservedActive):root.selectedMode==="ethernet"?"LINK "+ReadPolicy.speedLabel(root.networkSource.ethernetObservedMbps,root.networkSource.ethernetSampleKnown&&(root.networkSource.ethernetCarrierKnown===true?root.networkSource.ethernetObservedCarrier:root.networkSource.ethernetObservedConnected)):(root.bluetoothAdapters.some(a=>a.discovering===true)?"DISCOVERY ACTIVE // OBSERVING":"PASSIVE OBSERVATION // NO DISCOVERY REQUEST")
                            elide:Text.ElideRight
                        }
                        Row{width:parent.width;height:visible?28:0;visible:root.lastUsedMode&&!root.savedProfilesMode;spacing:4
                            NetworkSettingsModeButton{objectName:"networkMemoryHistory";width:(parent.width-4)/2;height:parent.height;textOnly:true;bordered:true;labelText:"History";selected:root.memoryTab==="history";onTriggered:root.setMemoryTab("history")}
                            NetworkSettingsModeButton{objectName:"networkMemoryFavorites";width:(parent.width-4)/2;height:parent.height;textOnly:true;bordered:true;labelText:"Favorites";selected:root.memoryTab==="favorites";onTriggered:root.setMemoryTab("favorites")}
                        }
                        Grid{
                            id:wifiActionStrip
                            width:parent.width;columns:width<136?1:2;height:visible?(columns===1?60:28):0;visible:!root.savedProfilesMode&&root.selectedMode==="wifi"&&!!root.wifiActions;spacing:4
                            NetworkSettingsModeButton{
                                objectName:"networkWifiScan";width:parent.columns===1?parent.width:Math.max(0,parent.width-90);height:28;textOnly:true;bordered:true;preferredLabelFontSize:9
                                labelText:root.wifiActions?.scanActive?"STOP SCAN":"SCAN NETWORKS"
                                interactive:root.wifiActions?.scanActive||root.wifiActions?.scanAvailable===true
                                opacity:interactive?1:.45;selected:root.wifiActions?.scanActive===true
                                onTriggered:{root.actionNotice="";if(root.wifiActions.scanActive)root.wifiActions.stopScan();else root.wifiActions.requestScan()}
                            }
                            ActionButton{
                                id:radio;objectName:"networkWifiRadio";width:parent.columns===1?parent.width:86;height:28
                                readonly property bool redAction:root.wifiActions?.radioEnabled===true
                                accentColor:redAction?Colors.red:Colors.cyan
                                hoverForegroundColor:redAction?Colors.white:Colors.orange
                                keyboardSelectedForegroundColor:hoverForegroundColor
                                washSafePerimeter:true;perimeterGlowEnabled:true;wideGlowEnabled:false
                                acceptedButtons:Qt.LeftButton;showLabel:false
                                label:root.wifiActions?.hardwareEnabled?(redAction?"OFF":"ON"):"BLOCKED"
                                Accessible.name:root.wifiActions?.radioEnabled?"Turn Wi-Fi off":"Turn Wi-Fi on"
                                available:root.wifiActions?.radioAvailable===true;unavailableOpacity:.45
                                // The whole glyph/legend row owns exactly one rendered source, not an independent sampled copy.
                                contentGlowEnabled:false;contentGlowSource:null
                                Row{id:radioArtwork;objectName:"networkWifiRadioArtwork";anchors.centerIn:parent;spacing:4
                                    layer.enabled:visible&&Window.window!==null&&GraphicsInfo.api!==GraphicsInfo.Software
                                    layer.effect:DropShadow{
                                        horizontalOffset:0;verticalOffset:0;transparentBorder:true
                                        radius:radio.contentGlowRadius;samples:radio.contentGlowSamples
                                        color:Qt.rgba(radio.contentGlowColor.r,radio.contentGlowColor.g,radio.contentGlowColor.b,radio.contentGlowColor.a*radio.effectiveContentGlowOpacity)
                                    }
                                    GohuText{objectName:"networkWifiPowerGlyph";visible:root.wifiActions?.hardwareEnabled===true;text:"⏻";font.pixelSize:20;color:radio.foregroundColor}
                                    GohuText{objectName:"networkWifiRadioLegend";visible:radio.label!=="OFF";anchors.verticalCenter:parent.verticalCenter;text:radio.label;font.pixelSize:9;color:radio.foregroundColor}
                                }
                                onTriggered:{root.actionNotice="";root.wifiActions.requestRadio(!root.wifiActions.radioEnabled)}
                            }
                        }
                        NetworkSettingsModeButton{objectName:"networkAddProfile";width:parent.width;height:visible?28:0;visible:(root.creationSupported||root.vpnMode)&&!root.savedProfilesMode;textOnly:true;bordered:true;labelText:"ADD NETWORK";interactive:root.creationSupported&&!profiles.busy&&!profiles.outcomeUnknown;opacity:interactive?1:.45;onTriggered:root.openCreate()}
                        NetworkHashText{width:parent.width;visible:!root.savedProfilesMode&&root.selectedMode==="wifi"&&!!root.wifiActions&&(!!root.wifiActions.scanNotice||!!root.wifiActions.radioNotice)
                            text:[root.wifiActions?.scanNotice,root.wifiActions?.radioNotice].filter(s=>!!s).join(" // ");font.pixelSize:9;color:Colors.cyan;wrapMode:Text.Wrap}
                        Rectangle{width:parent.width;height:1;color:Colors.cyan;opacity:.55}
                    }
                    Item{
                        id:listHost;visible:!root.settingsMode
                        anchors{left:parent.left;right:parent.right;top:summary.bottom;bottom:footer.top;topMargin:5;bottomMargin:5}
                        ListView{
                            id:devices;objectName:"networkDeviceList";anchors.fill:parent;anchors.rightMargin:rail.visible?rail.reservedExtent:0
                            clip:true;spacing:3;boundsBehavior:Flickable.StopAtBounds;keyNavigationEnabled:false
                            // Qt 6.11 can drain the reusable descriptor pool during a
                            // geometry polish while inner sampled effects still hold
                            // window-owned textures. Keep bounded visible delegates,
                            // but never put these effect-rich rows into that pool.
                            reuseItems:false;cacheBuffer:64
                            model:visibleRows
                            visible:!root.savedProfilesMode&&!root.extraType&&!root.hotspotMode
                            delegate:Rectangle{
                                id:entry
                                required property var holder
                                property var heldHolder:null
                                property bool holderReady:false
                                function retainHolder(){
                                    if(!holderReady||heldHolder===holder)return;
                                    releaseHolder();
                                    heldHolder=holder;
                                    if(heldHolder)heldHolder.retain();
                                }
                                function releaseHolder(){
                                    const old=heldHolder;heldHolder=null;
                                    if(old)old.release();
                                }
                                onHolderChanged:retainHolder()
                                Component.onCompleted:{holderReady=true;retainHolder()}
                                Component.onDestruction:releaseHolder()
                                ListView.onPooled:{holderReady=false;releaseHolder()}
                                ListView.onReused:{holderReady=true;retainHolder()}
                                readonly property var modelData:holder?.record??null
                                readonly property bool retiring:!holder||holder.retiring||holder.mode!==root.selectedMode||!modelData||!root.menuOpen
                                visible:!retiring;enabled:!retiring
                                ListView.delayRemove:retiring&&retirementDelay.running
                                Timer{id:retirementDelay;interval:64;running:entry.retiring;repeat:false}
                                required property int index
                                objectName:"networkDeviceRow_"+index
                                width:devices.width;height:42+passwordHeight+infoTopGap+infoHeight;color:rowFace.color;border.width:1;border.color:rowFace.border.color
                                readonly property alias keyboardFace:rowFace
                                readonly property bool emphasized:rowFace.pressed||rowFace.selected||rowFace.hovered
                                function bodyInk(idle){return emphasized?rowFace.primaryColor:idle}
                                readonly property real passwordHeight:passwordLoader.active?(passwordLoader.item?.implicitHeight??100):0
                                readonly property real infoTopGap:infoLoader.active?4:0
                                readonly property real infoHeight:infoLoader.active?(infoLoader.item?.implicitHeight??0):0
                                readonly property bool admissionChoice:!retiring&&root.wifiActions?.phase==="admission-choice"&&root.wifiActions.pendingTarget===target
                                readonly property bool infoSelected:!retiring&&(root.isInfoSelected(modelData,target)||admissionChoice)
                                readonly property bool wifi:holder?.mode==="wifi"
                                readonly property bool bt:holder?.mode==="bluetooth"
                                readonly property bool wrapped:wifi&&!!root.wifiActions?.displayRows
                                readonly property var target:retiring?null:wrapped?root.wifiActions.rowTarget(modelData):modelData
                                readonly property var observation:target??modelData
                                readonly property bool retained:wrapped&&modelData?.retained===true
                                readonly property bool inViewport:!retiring&&devices.visible&&y+height>devices.contentY&&y<devices.contentY+devices.height
                                readonly property int signalPercent:ReadPolicy.signalPercent(observation?.signalStrength)
                                readonly property bool connectedWifi:wifi&&!retained&&observation?.connected===true
                                // Use the actual NetworkManager known/saved flag, not the SSID or a favorite.
                                readonly property bool inactiveSavedWifi:wifi&&!retiring&&observation?.connected!==true&&observation?.known===true
                                readonly property color signalInk:retained||signalPercent<0?Colors.white:Colors[ReadPolicy.signalInkName(observation?.signalStrength)]
                                readonly property bool actualPending:!!target&&(target.stateChanging===true||(root.wifiActions?.pendingTarget===target&&root.wifiActions.phase==="connecting"))
                                readonly property bool enteringEnterprise:!retiring&&wifi&&root.wifiActions?.needsEnterprise===true&&root.wifiActions.pendingTarget===target
                                readonly property bool enteringPassword:!retiring&&wifi&&(root.wifiActions?.needsPassword===true||enteringEnterprise)&&root.wifiActions.pendingTarget===target
                                function revealEditor(){if(enteringPassword)editorReveal.restart();}
                                function revealInfo(){if(infoSelected&&!enteringPassword)infoReveal.restart();}
                                Timer{id:infoReveal;interval:60;repeat:false;onTriggered:{
                                    if(!entry.infoSelected||entry.enteringPassword)return;
                                    devices.forceLayout();const low=entry.mapToItem(devices,0,0).y,high=low+entry.height;
                                    if(entry.height>devices.height){if(low!==0)devices.contentY+=low;}
                                    else if(high>devices.height)devices.contentY+=high-devices.height+3;
                                    else if(low<0)devices.contentY+=low;
                                }}
                                Timer{id:editorReveal;interval:60;repeat:false;onTriggered:{
                                    if(!entry.enteringPassword)return;
                                    devices.forceLayout();
                                    const low=entry.mapToItem(devices,0,0).y,high=low+42+entry.passwordHeight;
                                    if(entry.enteringEnterprise&&entry.height>devices.height){if(low!==0)devices.contentY+=low;}
                                    else if(high>devices.height)devices.contentY+=high-devices.height+3;
                                    else if(low<0)devices.contentY+=low;
                                }}
                                onEnteringPasswordChanged:revealEditor()
                                onHeightChanged:{revealEditor();revealInfo();}
                                onInfoSelectedChanged:revealInfo()
                                readonly property bool actionAvailable:!retiring&&(wifi?
                                    (root.wifiActions?root.wifiActions.canRequest(target)===true:root.networkSource.wifiObservedEnabled===true&&(modelData?.known===true||modelData?.connected===true)&&modelData?.stateChanging!==true):
                                    bt&&root.adapterFor(modelData)?.enabled===true&&modelData?.paired===true&&modelData?.blocked!==true&&modelData?.pairing!==true)
                                ModeButton{
                                    id:rowFace;objectName:"networkDeviceSelect_"+entry.index;anchors.fill:parent
                                    customArtwork:true;primaryGlowEnabled:false;labelGlowEnabled:false;bordered:true;selected:entry.infoSelected
                                    idleFillColor:Colors.dark;idlePrimaryColor:entry.connectedWifi?entry.signalInk:entry.observation?.connected===true?Colors.omnitrix:entry.inactiveSavedWifi?Colors.blue:Colors.rose
                                    // Ordinary ModeButton owns the complete face, including the expanded information.
                                    // Connected strength is the idle rim/name identity, never an interaction-state override.
                                    activeFocusOnTab:true;keyboardActive:activeFocus&&(keyboardBody.deviceCursor===entry.index||!pointerInside);keyboardSelected:activeFocus&&(keyboardBody.deviceCursor===entry.index||selected)
                                    Accessible.name:"Connection information for "+ReadPolicy.safeObservedName(entry.observation?.name,"device")
                                    doubleClickEnabled:entry.wifi&&root.canOpenProfile(entry.target)&&!profiles.busy
                                    onTriggered:{keyboardBody.zone="content";keyboardBody.deviceCursor=entry.index;keyboardBody.deviceCursorHolder=entry.holder;root.selectObservation(entry.modelData,entry.target)}
                                    onDoubleTriggered:if(doubleClickEnabled&&root.openProfileContext(entry.target))root.clearInfo()
                                    Keys.onPressed:event=>{if(root.handleStandardKey(event.key,event.modifiers))event.accepted=true}
                                    Keys.onReturnPressed:event=>{if(root.handleStandardKey(event.key,event.modifiers))event.accepted=true;else triggered()}
                                    Keys.onSpacePressed:triggered()
                                }
                                NetworkFavoriteButton{id:favoriteButton;objectName:"networkDeviceFavorite_"+entry.index;z:3;anchors{left:parent.left;leftMargin:1;top:parent.top;topMargin:7} favoriteStore:root.favoriteStore;favoriteKey:entry.retiring?"":root.observationFavoriteKey(entry.target,entry.holder?.mode??"");motionActive:entry.inViewport&&!entry.retiring}
                                Column{
                                    property string documentSelectionRole:"control"
                                    z:2;anchors{left:favoriteButton.right;leftMargin:2;right:cancelAction.visible?cancelAction.left:action.visible?action.left:gear.left;rightMargin:5;top:parent.top;topMargin:5}
                                    spacing:2
                                    NetworkHashText{glowEnabled:entry.inViewport;objectName:"networkDeviceName_"+entry.index;literalText:true;width:parent.width;font.pixelSize:11;color:entry.bodyInk(entry.connectedWifi?entry.signalInk:entry.observation?.connected===true?Colors.omnitrix:entry.inactiveSavedWifi?Colors.blue:Colors.white);text:ReadPolicy.safeObservedName(entry.observation?.name);textFormat:Text.PlainText;elide:Text.ElideRight}
                                    Row{
                                        width:parent.width;spacing:0
                                        NetworkHashText{glowEnabled:entry.inViewport;
                                            id:statusLabel;objectName:"networkDeviceStatus_"+entry.index
                                            width:Math.min(implicitWidth,parent.width);font.pixelSize:9
                                            color:entry.bodyInk(entry.observation?.connected===true?Colors.cyan:entry.wifi&&entry.observation?.known===true?Colors.blue:Colors.cyan)
                                            text:entry.observation?.connected===true?"CONNECTED":entry.wifi?(entry.observation?.known===true?"SAVED":"PROFILE NOT SAVED"):entry.bt?(entry.modelData?.paired===true?"PAIRED":"NOT PAIRED"):ReadPolicy.wiredStatus(entry.modelData)
                                            textFormat:Text.PlainText;elide:Text.ElideRight
                                        }
                                        NetworkHashText{glowEnabled:entry.inViewport;visible:entry.connectedWifi;width:implicitWidth;font.pixelSize:9;color:entry.bodyInk(Colors.white);text:"  •  "}
                                        NetworkHashText{glowEnabled:entry.inViewport;visible:entry.connectedWifi;objectName:"networkDeviceSignalValue_"+entry.index;width:implicitWidth;font.pixelSize:9;color:entry.bodyInk(entry.signalInk);text:entry.signalPercent>=0?String(entry.signalPercent):"--"}
                                        NetworkHashText{glowEnabled:entry.inViewport;visible:entry.connectedWifi&&entry.signalPercent>=0;width:implicitWidth;font.pixelSize:9;color:entry.bodyInk(Colors.white);text:"%"}
                                        NetworkHashText{glowEnabled:entry.inViewport;visible:entry.connectedWifi;width:implicitWidth;font.pixelSize:9;color:entry.bodyInk(Colors.white);text:"  •  "}
                                        NetworkHashText{glowEnabled:entry.inViewport;visible:entry.connectedWifi;objectName:"networkDeviceRxLink_"+entry.index;width:Math.max(0,parent.width-x);font.pixelSize:9;color:entry.bodyInk(Colors.cyan);speedNotation:true;text:"RX LINK "+ReadPolicy.speedLabel(root.networkSource.observedWifiLinkMbps,entry.target===root.networkSource.wifiObservedActive);elide:Text.ElideRight}
                                        NetworkHashText{glowEnabled:entry.inViewport;
                                            visible:!entry.connectedWifi;literalValues:entry.bt?[ReadPolicy.safeObservedName(root.adapterFor(entry.modelData)?.name,"ADAPTER")]:[];literalText:entry.emphasized;telemetry:!entry.emphasized;percentageColor:entry.bodyInk(entry.signalInk);width:Math.max(0,parent.width-statusLabel.width);font.pixelSize:9;color:entry.bodyInk(Colors.cyan);textFormat:Text.PlainText
                                            text:(entry.bt&&root.bluetoothAdapters.length>1?"  •  "+ReadPolicy.safeObservedName(root.adapterFor(entry.modelData)?.name,"ADAPTER"):"")
                                                +(entry.wifi&&root.wifiActions&&entry.observation?"  •  "+root.wifiActions.securityLabel(entry.observation):"")
                                                +(entry.retained?"  •  LAST SEEN":"")
                                                +(entry.wifi?"  •  SIGNAL "+(entry.signalPercent>=0?entry.signalPercent+"%":"--"):"")
                                            elide:Text.ElideRight
                                        }
                                    }
                                }
                                NetworkConnectionSatelliteButton{
                                    id:action;objectName:"networkDeviceAction_"+entry.index;z:3
                                    anchors{right:gear.left;rightMargin:3;top:parent.top;topMargin:7}
                                    iconConnect:entry.wifi&&!entry.enteringPassword
                                    disconnecting:iconConnect&&entry.connectedWifi
                                    enteringPassword:entry.enteringPassword;actualPending:entry.actualPending;inViewport:entry.inViewport
                                    signalStrength:entry.observation?.signalStrength;signalStale:entry.retained
                                    mutedObservation:entry.retained||!entry.target||entry.signalPercent<0
                                    satelliteObjectName:"networkConnectSatellite_"+entry.index
                                    visible:(entry.wifi||entry.bt)&&!entry.enteringPassword
                                    interactive:entry.actionAvailable;opacity:interactive?1:.45
                                    labelText:entry.enteringPassword?"CANCEL":entry.observation?.connected===true?"DISCONNECT":entry.target?.stateChanging?"WORKING...":"CONNECT"
                                    Accessible.name:labelText+" "+ReadPolicy.safeObservedName(entry.observation?.name,"device")
                                    Accessible.description:iconConnect?(entry.retained?"Last observed signal ":entry.signalPercent<0?"Signal unavailable":"Current signal ")+(entry.signalPercent>=0?entry.signalPercent+"%":""):""
                                    onTriggered:if(entry.enteringPassword){if(entry.enteringEnterprise)root.wifiActions.cancelEnterprise();else root.wifiActions.cancelPassword();}else if(entry.target)root.connectionAction(entry.target)
                                }
                                CancelButton{
                                    id:cancelAction;objectName:"networkDeviceAction_"+entry.index;z:3
                                    anchors{right:gear.left;rightMargin:3;top:parent.top;topMargin:7}
                                    width:Math.min(96,parent.width*.36);height:28;visible:entry.enteringPassword
                                    hoverForegroundColor:Colors.white;keyboardSelectedForegroundColor:Colors.white
                                    washSafePerimeter:true;perimeterGlowEnabled:true;wideGlowEnabled:false
                                    acceptedButtons:Qt.LeftButton;label:"CANCEL";labelPixelSize:9
                                    Accessible.name:"Cancel password for "+ReadPolicy.safeObservedName(entry.observation?.name,"device")
                                    onTriggered:if(entry.enteringEnterprise)root.wifiActions.cancelEnterprise();else root.wifiActions.cancelPassword()
                                }
                                ModeButton{
                                    id:gear;objectName:"networkDeviceGear_"+entry.index;z:3
                                    anchors{right:trashAction.left;rightMargin:3;top:parent.top;topMargin:7}
                                    width:28;height:28;textOnly:true;bordered:true;settingsArtwork:true;labelText:"";labelFontSize:14
                                    idlePrimaryColor:Colors.yellow;selectedPrimaryColor:Colors.yellow
                                    interactive:root.canOpenProfile(entry.target)&&!profiles.busy
                                    opacity:interactive?1:.4
                                    Accessible.name:"Connection settings for "+ReadPolicy.safeObservedName(entry.observation?.name,"device")
                                    Accessible.description:interactive?"Open exact saved NetworkManager profile":"No supported saved profile identity observed"
                                    onTriggered:root.openProfileContext(entry.target)
                                }
                                NetworkProfileTrashButton{
                                    id:trashAction;objectName:"networkDeviceTrash_"+entry.index;z:3
                                    anchors{right:burn.left;rightMargin:3;top:parent.top;topMargin:7}
                                    width:28;height:28;available:root.trashReviewAvailable(entry.target);unavailableOpacity:.4
                                    selected:root.burnContext?.target===entry.target&&root.burnContext?.operation==="trash"
                                    Accessible.name:"Move saved profile to Trash for "+ReadPolicy.safeObservedName(entry.observation?.name,"device")
                                    onClicked:root.trashButtonPressed(entry.modelData,entry.target)
                                }
                                BurnButton{
                                    id:burn;receiptVisualLayer:inlineBurnReceipt;objectName:"networkDeviceBurn_"+entry.index;z:3
                                    anchors{right:parent.right;rightMargin:4;top:parent.top;topMargin:7}
                                    width:28;height:28;available:root.burnReviewAvailable(entry.target)||burnWorking||burnTerminal
                                    property string resolvedKey:""
                                    legacyOwnerConfirmation:resolvedKey.length===0
                                    acceptedButtons:legacyOwnerConfirmation&&!root.trashedMatches(entry.target).some(r=>r.trashCanBurn&&root.exactTrashAssociation(entry.target,r))?Qt.LeftButton:Qt.LeftButton|Qt.RightButton
                                    burnTargetKey:resolvedKey
                                    interactive:root.burnReviewAvailable(entry.target)&&!burnWorking
                                    opacity:available?1:.4
                                    Accessible.name:"Forget saved profile for "+ReadPolicy.safeObservedName(entry.observation?.name,"device")
                                    Accessible.description:available?"Review and explicitly confirm removal of an exact saved profile":"No saved profile identity to forget"
                                    onClicked:event=>{if(legacyOwnerConfirmation)root.burnButtonPressed(entry.modelData,entry.target,burn,event.button===Qt.RightButton)}
                                    onBurnCommitRequested:(key,token)=>root.confirmBurn(burn,key,token)
                                    onBurnStateChanged:if(burnState==="idle"&&resolvedKey.length){resolvedKey="";if(root.burnContext?.button===burn)root.clearBurn()}
                                }
                                Rectangle{objectName:"networkDeviceDetailsDivider_"+entry.index;visible:entry.passwordHeight>0||entry.infoHeight>0;z:3
                                    anchors{left:parent.left;right:parent.right;top:parent.top;topMargin:41;leftMargin:1;rightMargin:1}
                                    height:1;color:rowFace.border.color}
                                Loader{id:passwordLoader;anchors{left:parent.left;right:parent.right;top:parent.top;topMargin:42;leftMargin:5;rightMargin:5}
                                    active:entry.enteringPassword;sourceComponent:entry.enteringEnterprise?enterpriseEditor:passwordEditor}
                                Component{id:enterpriseEditor;NetworkWifiEnterprisePane{actionOwner:root.wifiActions}}
                                Component{id:passwordEditor;NetworkWifiPasswordPane{actionOwner:root.wifiActions}}
                                Loader{
                                    id:infoLoader;anchors{left:parent.left;right:parent.right;top:parent.top;topMargin:42+entry.passwordHeight+entry.infoTopGap;leftMargin:5;rightMargin:5}
                                    active:entry.infoSelected
                                    sourceComponent:Column{
                                        width:infoLoader.width;spacing:4
                                        NetworkHashText{objectName:"networkInfoHeading_"+entry.index;width:parent.width;text:entry.retained||!entry.target?"LAST OBSERVED // INFORMATION":"CONNECTION INFORMATION";font.pixelSize:10;color:entry.bodyInk(Colors.magenta);wrapMode:Text.Wrap}
                                        Repeater{
                                            model:ReadPolicy.observationInfo(entry.holder?.mode??"",entry.observation,entry.target,entry.bt?root.adapterFor(entry.target):null,root.networkSource.wifiObservedActive,root.networkSource.observedWifiLinkMbps)
                                            NetworkHashText{required property var modelData;objectName:"networkInfoValue_"+entry.index+"_"+modelData[0];literalText:entry.emphasized;telemetry:!entry.emphasized&&modelData[0]==="SIGNAL";literalValues:modelData[0]==="SIGNAL"?[]:[modelData[1]];percentageColor:entry.bodyInk(entry.signalInk);width:parent.width;text:modelData[0]+" // "+modelData[1];font.pixelSize:10;color:entry.bodyInk(Colors.white);textFormat:Text.PlainText;wrapMode:Text.Wrap}
                                        }
                                        NetworkHashText{visible:entry.wifi;width:parent.width;text:"SECURITY // "+(root.wifiActions?.securityLabel(entry.observation)??"UNAVAILABLE");font.pixelSize:10;color:entry.bodyInk(Colors.cyan);textFormat:Text.PlainText;wrapMode:Text.Wrap}
                                        Column{
                                            width:parent.width;spacing:3;visible:entry.admissionChoice
                                            NetworkHashText{width:parent.width;text:"CHOOSE EXACT SAVED WI-FI PROFILE";font.pixelSize:10;color:Colors.magenta;wrapMode:Text.Wrap}
                                            Repeater{model:entry.admissionChoice?root.wifiActions.admissionChoices:[]
                                                NetworkSettingsModeButton{required property var modelData;required property int index;objectName:"networkAdmissionChoice_"+index;width:parent.width;height:28;textOnly:true;bordered:true;preferredLabelFontSize:9
                                                    labelText:ReadPolicy.safeObservedName(modelData.name)+" // "+modelData.id.slice(-8)+(modelData.trash?" // RESTORE":modelData.active?" // ACTIVE":"")
                                                    interactive:!modelData.active;onTriggered:root.wifiActions.chooseAdmissionCandidate(modelData)}
                                            }
                                            CancelButton{objectName:"networkAdmissionCancel";width:parent.width;height:28;label:"CANCEL";hoverForegroundColor:Colors.white;keyboardSelectedForegroundColor:Colors.white;washSafePerimeter:true;perimeterGlowEnabled:true;wideGlowEnabled:false;acceptedButtons:Qt.LeftButton;onTriggered:root.wifiActions.cancelAdmission()}
                                        }
                                        Column{
                                            width:parent.width;spacing:3;visible:!!root.burnContext&&root.burnContext.target===entry.target
                                            Rectangle{width:parent.width;height:1;color:entry.bodyInk(Colors.rose)}
                                            NetworkHashText{objectName:"networkBurnNotice";width:parent.width;text:root.burnNotice;font.pixelSize:10;color:entry.bodyInk(Colors.yellow);wrapMode:Text.Wrap;textFormat:Text.PlainText}
                                            Repeater{model:root.burnCandidates
                                                NetworkSettingsModeButton{required property var modelData;required property int index;objectName:"networkBurnProfile_"+index;width:parent.width;height:28;textOnly:true;bordered:true;labelText:ReadPolicy.safeObservedName(modelData.name)+" // "+modelData.id.slice(-8)+(modelData.trashState?" // TRASHED":modelData.active?" // ACTIVE":"");preferredLabelFontSize:9;selected:ReadPolicy.exactProfileReceipt(root.burnCandidate,modelData);interactive:!profiles.busy;onTriggered:root.chooseBurn(modelData)}
                                            }
                                            NetworkHashText{visible:root.burnCandidate?.active===true;width:parent.width;text:"DISCONNECT ACTIVE PROFILE, THEN REVIEW AGAIN.";font.pixelSize:10;color:entry.bodyInk(Colors.cyan);wrapMode:Text.Wrap}
                                            Row{width:parent.width;height:30;spacing:4
                                                CancelButton{objectName:"networkBurnCancel";width:(parent.width-8)/3;height:30;label:"CANCEL";hoverForegroundColor:Colors.white;keyboardSelectedForegroundColor:Colors.white;washSafePerimeter:true;perimeterGlowEnabled:true;wideGlowEnabled:false;acceptedButtons:Qt.LeftButton;available:!profiles.busy;onTriggered:root.clearBurn()}
                                                NetworkSettingsModeButton{objectName:"networkBurnRefresh";width:(parent.width-8)/3;height:30;textOnly:true;bordered:true;labelText:"REVIEW";interactive:!profiles.busy;onTriggered:root.startBurn(entry.modelData,entry.target,root.burnContext?.operation??"burn",burn)}
                                                NetworkHashText{visible:root.burnContext?.operation==="burn";width:(parent.width-8)/3;height:30;verticalAlignment:Text.AlignVCenter;text:"SAME FLAME";font.pixelSize:9;color:entry.bodyInk(Colors.red);wrapMode:Text.Wrap}
                                                NetworkProfileTrashButton{objectName:"networkTrashConfirm";visible:root.burnContext?.operation==="trash";width:(parent.width-8)/3;height:30;available:root.canConfirmBurn();onClicked:root.confirmTrash()}
                                            }
                                        }
                                        Item{width:parent.width;height:2}
                                    }
                                }
                            }
                        }
                        Loader{anchors.fill:parent;active:root.menuOpen&&root.hotspotMode&&!root.savedProfilesMode;sourceComponent:NetworkHotspotPane{owner:profiles;favoriteStore:root.favoriteStore;onEditRequested:row=>{root.profileContext={ids:[row.id],title:row.name,receipt:{id:row.id,path:row.path,owner:row.owner}};root.savedProfilesMode=true}}}
                        Flickable{
                            id:extraView;objectName:"networkExtraTypeInventory";anchors.fill:parent;anchors.rightMargin:extraBar.visible?extraBar.reservedExtent:0
                            visible:root.extraType&&!root.savedProfilesMode&&!nativeVpn.activeForm;clip:true;contentWidth:width;contentHeight:extraRows.implicitHeight;boundsBehavior:Flickable.StopAtBounds
                            Column{id:extraRows;width:extraView.width;spacing:5
                                NetworkHashText{objectName:"networkVpnEditorStatus";width:parent.width;visible:(root.vpnMode||root.lastUsedMode)&&(vpnEditor.status.length>0||nativeVpn.status.length>0);text:nativeVpn.status||vpnEditor.status;font.pixelSize:10;color:vpnEditor.hold||nativeVpn.hold?Colors.orange:Colors.cyan;wrapMode:Text.Wrap}
                                NetworkHashText{width:parent.width;visible:root.vpnMode;text:"NETWORKMANAGER VPN PLUGIN";font.pixelSize:10;color:Colors.cyan}
                                NetworkHashText{objectName:"networkVpnPluginStatus";width:parent.width;visible:root.vpnMode&&!!root.extraReceipt;text:!root.extraReceipt?.plugin?.installed?"PLUGIN NOT INSTALLED OR UNAVAILABLE":!root.extraReceipt.plugin.protocolAvailable?"PLUGIN INSTALLED // PROTOCOL UNAVAILABLE":"PLUGIN INSTALLED // "+(root.extraReceipt.plugin.protocol||root.extraReceipt.plugin.plugin).toUpperCase()+" AVAILABLE";font.pixelSize:10;color:root.extraReceipt?.plugin?.protocolAvailable?Colors.white:Colors.yellow;wrapMode:Text.Wrap}
                                NetworkHashText{width:parent.width;visible:root.vpnMode&&Number(root.extraReceipt?.unclassifiedCount??0)>0;text:String(root.extraReceipt?.unclassifiedCount??0)+" UNCLASSIFIED OPENCONNECT PROFILE(S) // NOT MISLABELED";font.pixelSize:9;color:Colors.yellow;wrapMode:Text.Wrap}
                                NetworkHashText{width:parent.width;visible:root.vpnMode&&!!root.extraReceipt?.plugin?.installed;text:root.extraReceipt?.plugin?.editorPresent===true?"EDITOR PLUGIN FILE PRESENT":"EDITOR PLUGIN FILE UNAVAILABLE";font.pixelSize:9;color:Colors.cyan;wrapMode:Text.Wrap}
                                NetworkHashText{width:parent.width;visible:!root.vpnMode&&!root.lastUsedMode;text:"OBSERVED DEVICES";font.pixelSize:10;color:Colors.cyan}
                                NetworkHashText{width:parent.width;visible:!root.vpnMode&&!root.lastUsedMode&&!!root.extraReceipt&&!root.extraReceipt.devices.length;text:"NO MATCHING HARDWARE OBSERVED";font.pixelSize:10;color:Colors.white}
                                Repeater{model:root.extraReceipt?.devices??[]
                                    Row{id:extraDeviceRow;required property var modelData;required property int index;width:parent.width;spacing:2
                                        NetworkFavoriteButton{id:extraDeviceFavorite;objectName:"networkExtraDeviceFavorite_"+extraDeviceRow.index;favoriteStore:root.favoriteStore;favoriteKey:"";motionActive:false}
                                        NetworkHashText{objectName:"networkExtraDevice_"+extraDeviceRow.index;width:Math.max(0,parent.width-extraDeviceFavorite.width-parent.spacing-12);literalText:true;text:extraDeviceRow.modelData.name+" // "+(extraDeviceRow.modelData.activated?"ACTIVATED":extraDeviceRow.modelData.managed?"OBSERVED":"UNMANAGED");font.pixelSize:11;color:Colors.white;wrapMode:Text.Wrap;textFormat:Text.PlainText}
                                    }
                                }
                                NetworkHashText{width:parent.width;text:root.favoritesMode?"FAVORITE NETWORKS":root.lastUsedMode?"RECENT SAVED PROFILES":"SAVED PROFILES";font.pixelSize:10;color:Colors.cyan}
                                NetworkHashText{objectName:"networkRecentExcluded";width:parent.width;visible:root.lastUsedMode&&!root.favoritesMode&&!!root.extraReceipt;text:String(root.extraReceipt?.unavailableTimeCount??0)+" WITHOUT USE TIME // "+String(root.extraReceipt?.trashExcludedCount??0)+" QUARANTINED EXCLUDED";font.pixelSize:9;color:Colors.cyan;wrapMode:Text.Wrap}
                                NetworkHashText{width:parent.width;visible:root.favoritesMode?!root.displayExtraProfiles.length:!!root.extraReceipt&&!root.displayExtraProfiles.length;text:root.favoritesMode?"NO NETWORK FAVORITES":"NO MATCHING SAVED PROFILES";font.pixelSize:10;color:Colors.white}
                                Repeater{model:root.displayExtraProfiles
                                    Row{id:extraProfileRow;required property var modelData;required property int index;width:parent.width;spacing:2
                                        NetworkFavoriteButton{id:extraProfileFavorite;objectName:"networkExtraFavorite_"+extraProfileRow.index;favoriteStore:root.favoriteStore;favoriteKey:extraProfileRow.modelData.favoriteKey??root.profileFavoriteKey(extraProfileRow.modelData,root.extraReceipt?.savedProfiles);motionActive:extraView.visible&&extraProfileRow.y+extraProfileRow.height>extraView.contentY&&extraProfileRow.y<extraView.contentY+extraView.height}
                                        NetworkHashText{id:extraProfileLabel;objectName:"networkExtraProfile_"+parent.index;width:Math.max(0,parent.width-extraProfileFavorite.width-parent.spacing-12-(gear.visible?gear.width+parent.spacing:0));literalText:true;text:parent.modelData.name+(parent.modelData.unavailable?" // NOT CURRENTLY AVAILABLE":parent.modelData.observation?" // "+(parent.modelData.observed?"OBSERVED":"NOT CHECKED / NOT OBSERVED")+(parent.modelData.security?" // "+parent.modelData.security.toUpperCase():""):" // "+(root.lastUsedMode?root.recentTypeLabel(parent.modelData):parent.modelData.nativeType.toUpperCase())+" // "+(parent.modelData.active?"ACTIVE CONNECTION":"SAVED")+(root.lastUsedMode&&!root.favoritesMode?"\nLAST USED // "+root.recentTime(parent.modelData.timestamp):""));font.pixelSize:11;color:Colors.white;wrapMode:Text.Wrap;textFormat:Text.PlainText
                                            Rectangle{anchors.fill:parent;visible:keyboardBody.zone==="content"&&keyboardBody.extraCursor===extraProfileRow.index;color:"transparent";border.width:1;border.color:Colors.orange;z:-1}}
                                        ModeButton{id:gear;objectName:"networkExtraProfileGear_"+parent.index;width:28;height:28;visible:root.canEditExtraProfile(parent.modelData);interactive:visible&&!profiles.busy;textOnly:true;bordered:true;settingsArtwork:true;labelText:"";labelFontSize:14;idlePrimaryColor:Colors.yellow;Accessible.name:"Edit exact saved profile "+parent.modelData.name;onTriggered:root.openExtraProfile(parent.modelData)}
                                    }
                                }
                            }
                        }
                        Item {
                            id:nativeVpnHostItem;anchors.fill:parent
                            Component.onCompleted:root.nativeVpnHost=nativeVpnHostItem
                            Component.onDestruction:if(root.nativeVpnHost===nativeVpnHostItem)root.nativeVpnHost=null
                        }
                        NeonScrollBar{id:extraBar;objectName:"networkExtraScrollbar";flickable:extraView;geometryHost:listHost;geometryMode:"viewport";viewportHasEndpointClearance:true;x:extraView.x+extraView.width+(reservedExtent-width)/2;visible:extraView.visible&&extraView.contentHeight>extraView.height}
                        Loader{
                            id:savedPaneLoader
                            anchors.fill:parent;active:root.menuOpen&&root.savedProfilesMode&&(!root.extraType||root.extraProfileEditable||root.lastUsedMode&&!!root.recentGearType)
                            sourceComponent:NetworkSavedProfilePane{owner:profiles;favoriteStore:root.favoriteStore;profileType:root.currentGearProfileType;context:root.profileContext;creatingProfile:root.creationMode;onCreated:row=>{root.creationMode=false;root.profileContext={ids:[row.id],title:row.name}};observedWifiNetwork:root.networkSource.wifiObservedActive;observedBluetoothDevices:root.bluetoothRows;onLeave:{root.savedProfilesMode=false;root.creationMode=false;root.profileContext=null;root.recentGearType="";if(root.extraProfileEditable||root.lastUsedMode)extraRefreshTimer.restart();}}
                        }
                        NeonScrollBar{id:rail;objectName:"networkDeviceScrollbar";flickable:devices;geometryHost:listHost;geometryMode:"viewport";viewportHasEndpointClearance:true;x:devices.x+devices.width+(reservedExtent-width)/2;accountForContentOrigin:true;visible:devices.visible&&devices.contentHeight>devices.height}
                        NetworkHashText{
                            anchors.fill:parent;visible:devices.visible&&devices.count===0;verticalAlignment:Text.AlignVCenter;horizontalAlignment:Text.AlignHCenter;wrapMode:Text.Wrap
                            text:root.selectedMode==="wifi"?"NO OBSERVED NETWORKS\nSCAN TO DISCOVER NEARBY WI-FI":root.selectedMode==="ethernet"?"NO WIRED DEVICES REPORTED":"NO BLUETOOTH DEVICES REPORTED"
                            font.pixelSize:10;color:Colors.white
                        }
                    }
                    Column{
                        id:footer;visible:!root.settingsMode;anchors{left:parent.left;right:parent.right;bottom:parent.bottom}
                                    spacing:3
                        NetworkHashText{
                            objectName:"networkActionNotice"
                            width:parent.width;visible:!root.hotspotMode;text:root.extraType?(root.lastUsedMode?"ACTUAL USE HISTORY // GEAR WHERE SUPPORTED":root.extraProfileEditable||root.vpnMode?"PROFILE SETTINGS APPLY NEXT CONNECTION // NO ACTIVATION":"INVENTORY ONLY // NO CONNECTION CHANGES"):root.actionNotice||(root.selectedMode==="wifi"&&root.wifiActions?.status?root.wifiActions.status:"")|| (root.selectedMode==="bluetooth"?"ONLY ALREADY-PAIRED DEVICES CAN CONNECT HERE.":"SELECT A NETWORK FOR INFORMATION. CONNECT AND FORGET ARE SEPARATE ACTIONS.")
                            font.pixelSize:9;color:Colors.cyan;wrapMode:Text.Wrap;elide:Text.ElideRight
                        }
                        ActionButton{repeatArtwork:true;repeatLifecycle:({phase:root.extraReadPhase,progress:-1});objectName:"networkExtraRefresh";width:parent.width;height:30;visible:root.extraType&&!root.savedProfilesMode;label:"REFRESH";labelPixelSize:10;accentColor:Colors.yellow;available:!profiles.busy;onTriggered:root.refreshExtraType()}
                        NetworkSettingsModeButton{
                            objectName:"networkSavedProfiles"
                            width:parent.width;height:30;visible:root.selectedMode!=="bluetooth"&&!root.hotspotMode&&!root.savedProfilesMode&&(!root.extraType||root.extraProfileEditable)
                            textOnly:true;bordered:true;labelText:"SAVED PROFILES";preferredLabelFontSize:10
                            interactive:!profiles.busy&&!root.wifiActions?.needsPassword&&!root.wifiActions?.needsEnterprise
                            onTriggered:{root.clearBurn();root.profileContext=null;root.savedProfilesMode=true;}
                            Keys.onReturnPressed:if(interactive){root.clearBurn();root.profileContext=null;root.savedProfilesMode=true;}
                        }
                    }
                    Loader{anchors.fill:parent;active:root.menuOpen&&root.settingsMode;sourceComponent:NetworkRailSettings{preferences:railPrefs;modes:root.modes}}
                }
            }
        }
    }
}

