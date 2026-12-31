import QtQuick
import QtTest
import "../../widgets"
Item{
    id:root;width:460;height:1000
    readonly property string a:"AQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQE="
    readonly property string b:"AgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgI="
    readonly property string c:"AwMDAwMDAwMDAwMDAwMDAwMDAwMDAwMDAwMDAwMDAwM="
    property var patch:({})
    property int changes:0
    NetworkWireGuardSettings{
        id:gear;width:root.width
        profile:({link:{type:"wireguard",applicable:true,interfaceName:"wg-fixture",privateKeyEditable:true,privateKeyFlags:0,listenPort:0,fwmark:0,mtu:0,peerRoutes:true,
                       peers:[{publicKey:root.a,allowedIps:["192.0.2.0/24"],endpoint:"example.invalid:51820",keepalive:25,presharedKeyFlags:0}]}})
        draft:root.patch
        onChanged:p=>root.patch=Object.assign({},root.patch,p)
        onDraftModified:root.changes++
    }
    TestCase{
        name:"WireGuardGear"
        when:windowShown
        function item(name){const i=findChild(gear,name);verify(i,name);return i}
        function click(name){wait(25);const i=item(name);mouseClick(i,i.width/2,i.height/2);wait(25)}
        function text(name,value){const i=item(name);i.forceActiveFocus();keyClick(Qt.Key_A,Qt.ControlModifier);for(const ch of value)keyClick(ch)}
        function test_exact_nested_peer_drafts(){
            text("networkWireGuardListenPortInput","51820");compare(root.patch.listenPort,51820)
            text("networkWireGuardFwmarkInput","123");compare(root.patch.fwmark,123)
            text("networkWireGuardMtuInput","1420");compare(root.patch.mtu,1420)
            click("networkWireGuardPeerRoutes");compare(root.patch.peerRoutes,false)
            const secret=item("networkWireGuardPrivateKey")
            compare(secret.text,"");compare(secret.echoMode,TextInput.Password)
            text("networkWireGuardPrivateKey",root.c)
            compare(secret.text,root.c);compare(gear.linkDraft().privateKey,root.c)
            click("networkWireGuardShowPrivate");compare(secret.echoMode,TextInput.Normal)
            click("networkWireGuardShowPrivate");compare(secret.echoMode,TextInput.Password)
            click("networkWireGuardPeer_0");verify(gear.peerOpen);verify(!gear.valid)
            compare(item("networkWireGuardPeerPublicKeyInput").text,root.a);compare(item("networkWireGuardPeerPsk").text,"")
            text("networkWireGuardPeerEndpointInput","changed.invalid:41194")
            click("networkWireGuardPeerCancel");verify(!gear.peerOpen);compare(gear.peers[0].endpoint,"example.invalid:51820")
            click("networkWireGuardPeerAdd");verify(gear.peerOpen)
            text("networkWireGuardPeerPublicKeyInput",root.b)
            text("networkWireGuardPeerAllowedIpsInput","198.51.100.0/24")
            text("networkWireGuardPeerEndpointInput","example.invalid:51820")
            text("networkWireGuardPeerKeepaliveInput","10")
            text("networkWireGuardPeerPsk",root.c)
            compare(item("networkWireGuardPeerPsk").echoMode,TextInput.Password)
            click("networkWireGuardShowPsk");compare(item("networkWireGuardPeerPsk").echoMode,TextInput.Normal)
            click("networkWireGuardPeerApply");verify(!gear.peerOpen);compare(gear.peers.length,2)
            const rows=gear.linkDraft().peers;compare(rows[0].originalKey,root.a);compare(rows[1].originalKey,"");compare(rows[1].presharedKey,root.c)
            click("networkWireGuardPeerDelete_0");compare(gear.peers.length,1);compare(gear.linkDraft().peers[0].publicKey,root.b)
            gear.clearSecrets();compare(secret.text,"");verify(!gear.showPrivate);verify(gear.linkDraft().privateKey===undefined);verify(gear.linkDraft().peers[0].presharedKey===undefined)
        }
    }
}
