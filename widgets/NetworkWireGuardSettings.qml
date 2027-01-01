import QtQuick
import "../components"

// Nonsecret projection + locally typed replacements only; never read keys.
Column {
    id:root
    property var profile:null
    property var draft:({})
    property bool admitted:true
    property bool creating:false
    signal changed(var patch)
    signal draftModified()
    spacing:5
    readonly property var info:profile?.link??({})
    readonly property bool supported:info.type==="wireguard"&&info.applicable===true
    property var peers:[]
    property bool peersTouched:false
    property bool privateTouched:false
    property bool showPrivate:false
    property bool showPsk:false
    property int peerIndex:-2 // -2 closed, -1 new
    property var peerEdit:null
    readonly property bool peerOpen:peerIndex>=-1&&peerEdit!==null
    readonly property bool touched:peersTouched||privateTouched
    function keyValid(s){return /^[A-Za-z0-9+/]{43}=$/.test(String(s))}
    function option(k){return draft[k]??info[k]}
    function number(s,max){const n=Number(s);return /^\d+$/.test(String(s))&&Number.isInteger(n)&&n>=0&&n<=max?n:null}
    readonly property bool valid:!supported||(!peerOpen&&/^[A-Za-z0-9_.-]{1,15}$/.test(String(option("interfaceName")??""))&&option("interfaceName")!=="."&&option("interfaceName")!==".."&&(!creating||privateTouched)&&(!privateTouched||keyValid(privateKey.text))&&Object.values(draft).every(v=>v!==null))
    function copyPeer(row){return {originalKey:row.publicKey,publicKey:row.publicKey,allowedIps:row.allowedIps??[],endpoint:row.endpoint??"",keepalive:row.keepalive??0,presharedKeyFlags:row.presharedKeyFlags??4}}
    function reset(){closePeer();privateKey.text="";privateTouched=false;showPrivate=false;peers=(info.peers??[]).map(copyPeer);peersTouched=false}
    function clearSecrets(){
        privateKey.text="";privateTouched=false;showPrivate=false
        peers=peers.map(row=>{const out=Object.assign({},row);delete out.presharedKey;return out})
        closePeer()
    }
    function linkDraft(){
        const out={}
        if(privateTouched)out.privateKey=privateKey.text
        if(peersTouched)out.peers=peers.map(row=>{
            const v={originalKey:row.originalKey,publicKey:row.publicKey,allowedIps:row.allowedIps,endpoint:row.endpoint,keepalive:row.keepalive}
            if(Object.prototype.hasOwnProperty.call(row,"presharedKey"))v.presharedKey=row.presharedKey
            return v
        })
        return out
    }
    function openPeer(i){
        if(peerOpen||!admitted)return
        peerIndex=i;peerEdit=i<0?{originalKey:"",publicKey:"",allowedIps:[],endpoint:"",keepalive:0,presharedKeyFlags:4}:Object.assign({},peers[i])
        publicField.text=peerEdit.publicKey;ipsField.text=peerEdit.allowedIps.join(", ");endpointField.text=peerEdit.endpoint;keepField.text=String(peerEdit.keepalive)
        psk.text=peerEdit.presharedKey??"";showPsk=false
    }
    function deletePeer(i){if(peerOpen||!admitted||i<0||i>=peers.length)return;const next=peers.slice();next.splice(i,1);peersTouched=true;peers=next;draftModified()}
    function closePeer(){peerIndex=-2;peerEdit=null;psk.text="";showPsk=false}
    function applyPeer(){
        if(!peerOpen||!peerValid)return false
        const row=Object.assign({},peerEdit,{publicKey:publicField.text,allowedIps:ipsField.text.split(/[,\n]/).map(v=>v.trim()).filter(Boolean),endpoint:endpointField.text,keepalive:number(keepField.text,65535)})
        if(psk.text.length)row.presharedKey=psk.text;else delete row.presharedKey
        const next=peers.slice();if(peerIndex<0)next.push(row);else next[peerIndex]=row
        peers=next;peersTouched=true;closePeer();draftModified();return true
    }
    readonly property bool peerValid:peerOpen&&keyValid(publicField.text)&&number(keepField.text,65535)!==null
        &&(!psk.text||keyValid(psk.text))&&!peers.some((p,i)=>i!==peerIndex&&p.publicKey===publicField.text)
    onProfileChanged:reset()
    onVisibleChanged:if(!visible){showPrivate=false;showPsk=false}
    Component.onCompleted:reset()
    NetworkHashText{visible:!root.supported;width:parent.width;text:"WIREGUARD SETTINGS UNAVAILABLE";color:Colors.cyan;font.pixelSize:10}
    Field{objectName:"networkWireGuardInterface";width:parent.width;caption:"INTERFACE NAME";text:String(root.option("interfaceName")??"");enabled:root.supported&&root.admitted;onEdited:v=>root.changed({interfaceName:v})}
    NetworkHashText{width:parent.width;text:"PRIVATE KEY // REPLACEMENT ONLY";color:Colors.cyan;font.pixelSize:10}
    Rectangle{width:parent.width;height:28;color:Colors.black;border.width:1;border.color:Colors.cyan
        TextInput{id:privateKey;objectName:"networkWireGuardPrivateKey";anchors.fill:parent;anchors.margins:4;color:Colors.white;font.pixelSize:11;clip:true;selectByMouse:true;maximumLength:44;echoMode:root.showPrivate?TextInput.Normal:TextInput.Password;passwordCharacter:"✦";enabled:root.supported&&root.admitted&&root.info.privateKeyEditable;Accessible.name:"Replacement WireGuard private key";onTextEdited:{root.privateTouched=text.length>0;root.draftModified()}}
        NetworkHashText{anchors.fill:privateKey;visible:!privateKey.text&&!privateKey.activeFocus;text:root.info.privateKeyEditable?"Saved key not read":"Externally managed key preserved";font.pixelSize:9;color:Colors.cyan;verticalAlignment:Text.AlignVCenter}
    }
    StarCheckModeButton{objectName:"networkWireGuardShowPrivate";width:parent.width;height:28;labelText:"Show Private Key";selected:root.showPrivate;interactive:root.admitted&&privateKey.enabled;onTriggered:root.showPrivate=!root.showPrivate}
    Field{objectName:"networkWireGuardListenPort";width:parent.width;caption:"LISTEN PORT (0 AUTOMATIC)";text:String(root.option("listenPort")??0);enabled:root.supported&&root.admitted;onEdited:v=>root.changed({listenPort:root.number(v,65535)})}
    Field{objectName:"networkWireGuardFwmark";width:parent.width;caption:"FWMARK (0 OFF)";text:String(root.option("fwmark")??0);enabled:root.supported&&root.admitted;onEdited:v=>root.changed({fwmark:root.number(v,4294967295)})}
    Field{objectName:"networkWireGuardMtu";width:parent.width;caption:"MTU (0 AUTOMATIC)";text:String(root.option("mtu")??0);enabled:root.supported&&root.admitted;onEdited:v=>root.changed({mtu:root.number(v,65535)})}
    StarCheckModeButton{objectName:"networkWireGuardPeerRoutes";width:parent.width;height:28;labelText:"Add Peer Routes";selected:root.option("peerRoutes")===true;interactive:root.supported&&root.admitted;onTriggered:root.changed({peerRoutes:!selected})}
    NetworkHashText{width:parent.width;text:"PEERS";color:Colors.cyan;font.pixelSize:11}
    Repeater{model:root.peers
        Row{
            id:peerRow
            required property int index
            required property var modelData
            width:root.width;height:28;spacing:3
            ModeButton{objectName:"networkWireGuardPeer_"+peerRow.index;width:parent.width-71;height:28;textOnly:true;bordered:true;labelText:peerRow.modelData.publicKey;interactive:root.admitted&&!root.peerOpen;onTriggered:root.openPeer(peerRow.index)}
            ActionButton{objectName:"networkWireGuardPeerDelete_"+peerRow.index;width:68;height:28;label:"DELETE";accentColor:Colors.red;interactive:root.admitted&&!root.peerOpen;onTriggered:root.deletePeer(peerRow.index)}
        }
    }
    ModeButton{objectName:"networkWireGuardPeerAdd";width:parent.width;height:28;textOnly:true;bordered:true;labelText:"ADD PEER";interactive:root.supported&&root.admitted&&!root.peerOpen&&root.peers.length<64;onTriggered:root.openPeer(-1)}
    Column{
        width:parent.width;spacing:4;visible:root.peerOpen
        NetworkHashText{width:parent.width;text:"PEER DRAFT // APPLY OR CANCEL";font.pixelSize:10;color:Colors.cyan}
        Field{id:publicField;objectName:"networkWireGuardPeerPublicKey";width:parent.width;caption:"PUBLIC KEY"}
        Field{id:ipsField;objectName:"networkWireGuardPeerAllowedIps";width:parent.width;caption:"ALLOWED IPS // COMMA SEPARATED"}
        Field{id:endpointField;objectName:"networkWireGuardPeerEndpoint";width:parent.width;caption:"ENDPOINT // HOST:PORT"}
        Field{id:keepField;objectName:"networkWireGuardPeerKeepalive";width:parent.width;caption:"PERSISTENT KEEPALIVE (SECONDS)"}
        NetworkHashText{width:parent.width;text:"PRESHARED KEY // OPTIONAL REPLACEMENT ONLY";font.pixelSize:10;color:Colors.cyan}
        Rectangle{width:parent.width;height:28;color:Colors.black;border.width:1;border.color:Colors.cyan
            TextInput{id:psk;objectName:"networkWireGuardPeerPsk";anchors.fill:parent;anchors.margins:4;color:Colors.white;font.pixelSize:11;clip:true;selectByMouse:true;maximumLength:44;echoMode:root.showPsk?TextInput.Normal:TextInput.Password;passwordCharacter:"✦";enabled:root.peerEdit?.presharedKeyFlags===0||root.peerEdit?.presharedKeyFlags===4;Accessible.name:"Replacement WireGuard preshared key"}
            NetworkHashText{anchors.fill:psk;visible:!psk.text&&!psk.activeFocus;text:"Saved key not read";font.pixelSize:9;color:Colors.cyan;verticalAlignment:Text.AlignVCenter}
        }
        StarCheckModeButton{objectName:"networkWireGuardShowPsk";width:parent.width;height:28;labelText:"Show Preshared Key";selected:root.showPsk;interactive:psk.enabled;onTriggered:root.showPsk=!root.showPsk}
        Row{width:parent.width;height:28;spacing:3
            ActionButton{objectName:"networkWireGuardPeerApply";width:(parent.width-3)/2;height:28;label:"APPLY PEER";available:root.peerValid&&root.admitted;onTriggered:root.applyPeer()}
            CancelButton{objectName:"networkWireGuardPeerCancel";width:(parent.width-3)/2;height:28;label:"CANCEL";onTriggered:root.closePeer()}
        }
    }
    NetworkHashText{width:parent.width;text:"Replacement requires all required stored keys together; unread keys and external custody are never overwritten.";font.pixelSize:9;color:Colors.cyan;wrapMode:Text.Wrap}
    component Field:Column{
        id:field
        property string caption:""
        property alias text:input.text
        signal edited(string value)
        spacing:3
        NetworkHashText{width:parent.width;text:field.caption;color:Colors.cyan;font.pixelSize:10}
        Rectangle{width:parent.width;height:28;color:Colors.black;border.width:1;border.color:input.activeFocus?Colors.magenta:Colors.cyan
            TextInput{id:input;objectName:field.objectName+"Input";anchors.fill:parent;anchors.margins:4;color:Colors.white;font.pixelSize:11;clip:true;selectByMouse:true;maximumLength:8192;readOnly:!field.enabled;Accessible.name:field.caption;onTextEdited:field.edited(text)}
        }
    }
}
