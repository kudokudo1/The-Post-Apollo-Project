import QtQuick
import QtTest
import Quickshell
import "widgets"
import "components"
ShellRoot{
    id:h
    QtObject{id:fixturePicker;property var lease:null;property int count:0
        function ownsGeneralPicker(owner){return lease&&lease.owner===owner}
        function cancelGeneralPick(owner,notify){if(!ownsGeneralPicker(owner))return false;const q=lease;lease=null;if(notify)q.canceled();return true}
        function beginGeneralPick(owner,spec,accepted,canceled){if(lease)return false;const q={owner:owner,accepted:accepted,canceled:canceled};lease=q;const n=count++;Qt.callLater(()=>{if(lease!==q)return;lease=null;if(n===1){q.canceled();return;}const path=Quickshell.env("PA_NETWORK_PICKER_ROOT")+"/"+(n===0?"selected.pac":"invalid.pac");q.accepted(["file://"+path.split("/").map(encodeURIComponent).join("/")]);});return true}
    }
    Component.onCompleted:CredenzaFilePicker.endpoint=fixturePicker

    property int stage:0
    property int ticks:0
    property int reads:0
    property int saves:0
    readonly property string uuid:"01000000-0000-4000-8000-000000000001"
    readonly property string imported:"function FindProxyForURL(url, host) {\n  return \"DIRECT\";\n}\n// synthetic π\n"
    property string savedScript:"function FindProxyForURL(url, host) { return \"DIRECT\"; } // existing"
    property var lastDraft:null
    property var ip:({method:"auto",addresses:[],gateway:"",dns:[],ignoreAutoDns:false,editable:true})
    property var profile:({id:uuid,path:"/org/freedesktop/NetworkManager/Settings/1",owner:":1.23",version:"7",name:"Fixture PAC",type:"wifi",ssid:"Fixture",active:false,autoconnect:true,priority:0,security:"wpa-psk",ipv4:ip,ipv6:ip,
        proxy:{method:1,browserOnly:false,pacUrl:"https://example.invalid/old.pac",pacUrlConfigured:true,pacUrlEditable:true,pacScriptConfigured:true,pacScriptEditable:true,editable:true}})
    QtObject{id:row;property string name:"Fixture";property bool connected:false;property bool known:true;property bool stateChanging:false;property real signalStrength:.74;property var nmSettings:[{uuid:h.uuid}]}
    QtObject{id:source;property var wifiActions:null;property var wifiObservedDevice:({name:"fixturewifi"});property var wifiObservedNetworks:[row];property bool wifiObservedEnabled:true;property var wifiObservedActive:null;property real observedWifiLinkMbps:-1;property var wiredObservedDevices:[];property bool ethernetSampleKnown:true;property bool ethernetObservedConnected:false;property string ethernetObservedName:"";property real ethernetObservedMbps:-1}
    QtObject{id:transport
        function submit(r,done){
            if(r.action==="list"){done({ok:true,profiles:[h.profile],owner:":1.23",devices:[]});return;}
            if(r.id!==h.uuid||r.path!==h.profile.path||r.owner!==h.profile.owner||r.version!==h.profile.version){done({ok:false,notice:"STALE"});return;}
            if(r.action==="read-proxy"){h.reads++;done({ok:true,proxyDetails:Object.assign({id:h.uuid,version:h.profile.version,pacScript:h.savedScript},h.profile.proxy)});return;}
            if(r.action==="edit"&&r.draft.proxy){
                h.saves++;h.lastDraft=r.draft.proxy;
                const patch=r.draft.proxy,next=Object.assign({},h.profile.proxy,patch);
                if(patch.pacScript!==undefined)h.savedScript=patch.pacScript;
                delete next.pacScript;next.pacScriptConfigured=!!h.savedScript;next.pacUrlConfigured=!!next.pacUrl;
                h.profile=Object.assign({},h.profile,{version:String(7+h.saves),proxy:next});done({ok:true,profile:h.profile,notice:"EXACT PAC SAVED"});return;
            }
            done({ok:false,notice:"REFUSED"});
        }
    }
    NetworkW{id:network;screen:Quickshell.screens[0];networkSource:source;profileTransport:transport;menuOpen:true}
    TestEvent{id:pointer}
    function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const x of i.children??[]){const v=find(x,n);if(v)return v;}return null}
    function get(n){return find(network.contentItem,n)}
    function option(c,i){const box=get(c);return box?find(box.popup?.contentItem,c+"Option_"+i)??find(box.popup?.contentItem?.contentItem,c+"Option_"+i):null}
    function click(i){return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    function reveal(i){const sc=get("networkProfileEditor");if(!sc||!i)return false;const pt=i.mapToItem(sc.contentItem,0,0);sc.contentY=Math.max(0,Math.min(sc.contentHeight-sc.height,pt.y-sc.height/2));return true}
    function check(ok,msg){if(!ok){console.error("NETWORK_PAC_NATIVE_FAIL",stage,msg);Qt.exit(1);}return ok}
    Timer{interval:180;repeat:true;running:true;onTriggered:{
        if(++h.ticks>240){h.check(false,"timeout");return;}
        const editor=get("networkProxySettings"),text=get("networkProfilePacScript"),url=get("networkProfilePacUrlInput"),importer=get("networkPacImport"),save=get("networkProfileSave");
        if(h.stage===0){if(!get("networkDeviceGear_0"))return;if(!h.check(h.click(get("networkDeviceGear_0")),"native exact gear"))return;h.stage++;return;}
        if(h.stage===1){const tab=get("networkProfileTab_proxy");if(!tab)return;if(!h.check(h.reads===0&&h.click(tab),"PAC source is not read by inventory, explicit Proxy tab only"))return;h.stage++;return;}
        if(h.stage===2){if(!editor||!text||!url)return;
            if(!h.check(h.reads===1&&text.text===h.savedScript&&url.enabled&&!text.readOnly&&h.saves===0,"exact explicit source read + editable URL despite existing PAC script"))return;
            if(!h.check(h.click(url)&&url.activeFocus,"actual clickable PAC URL"))return;url.clear();url.insert(0,"https://example.invalid/updated.pac");h.reveal(importer);h.stage++;return;}
        if(h.stage===3){if(!h.check(h.click(importer)&&editor.pickerPending&&h.saves===0,"actual local Credenza picker triggered by import"))return;h.stage++;return;}
        if(h.stage===4){if(editor.pickerPending)return;
            if(!h.check(text.text===h.imported&&editor.draft.pacScript===h.imported&&h.saves===0&&editor.valid,"actual selected file populates script for review without applying"))return;
            h.reveal(save);h.stage++;return;}
        if(h.stage===5){if(!h.check(h.click(save)&&h.saves===1&&h.lastDraft.pacUrl==="https://example.invalid/updated.pac"&&h.lastDraft.pacScript===h.imported&&h.savedScript===h.imported,"exact versioned URL and imported script Save receipt"))return;h.stage++;return;}
        if(h.stage===6){if(!text||text.text!==h.savedScript||editor.readingReceipt)return;h.reveal(importer);h.stage++;return;}
        if(h.stage===7){if(!h.check(h.click(importer)&&editor.pickerPending,"second import explicitly opens chooser"))return;h.stage++;return;}
        if(h.stage===8){if(editor.pickerPending)return;
            if(!h.check(editor.notice.includes("CANCELLED")&&text.text===h.imported&&h.saves===1&&!save.interactive,"actual cancelled import preserves existing exact script"))return;
            h.reveal(importer);h.stage++;return;}
        if(h.stage===9){if(!h.check(h.click(importer)&&editor.pickerPending,"third import invalid local source"))return;h.stage++;return;}
        if(h.stage===10){if(editor.pickerPending)return;if(!h.check(editor.notice.includes("REFUSED")&&text.text===h.imported&&h.saves===1&&!save.interactive,"invalid UTF-8 source refusal without changing draft"))return;
            h.reveal(get("networkProfileProxyMethodCombo"));h.stage++;return;}
        if(h.stage===11){if(!h.click(get("networkProfileProxyMethodCombo"))){h.check(false,"method dropdown");return}h.stage++;return;}
        if(h.stage===12){const n=h.option("networkProfileProxyMethodCombo",0);if(!n)return;if(!h.check(h.click(n)&&editor.confirmDisable&&editor.method===1&&text.text===h.imported&&h.saves===1,"None requests explicit clear, no silent loss"))return;h.reveal(get("networkProxyDisableCancel"));h.stage++;return;}
        if(h.stage===13){if(!h.check(h.click(get("networkProxyDisableCancel"))&&!editor.confirmDisable&&editor.method===1&&text.text===h.imported,"cancel None preserves configuration"))return;h.reveal(get("networkProfileProxyMethodCombo"));h.stage++;return;}
        if(h.stage===14){if(!h.click(get("networkProfileProxyMethodCombo"))){h.check(false,"second method dropdown");return}h.stage++;return;}
        if(h.stage===15){const n=h.option("networkProfileProxyMethodCombo",0);if(!n)return;if(!h.check(h.click(n)&&editor.confirmDisable,"confirm disable review"))return;h.reveal(get("networkProxyDisableConfirm"));h.stage++;return;}
        if(h.stage===16){if(!h.check(h.click(get("networkProxyDisableConfirm"))&&editor.method===0&&text.text===""&&url.text===""&&h.saves===1,"explicit draft clear both PAC fields"))return;h.reveal(save);h.stage++;return;}
        if(h.stage===17){if(!h.check(h.click(save)&&h.saves===2&&h.lastDraft.method===0&&h.lastDraft.pacScript===""&&h.lastDraft.pacUrl===""&&h.savedScript==="","actual explicit disable receipt"))return;console.info("NETWORK_PAC_NATIVE_PASS");Qt.quit();}
    }}
}
