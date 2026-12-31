import QtQuick
import Quickshell
import "components"
ShellRoot {
    id: h
    property int ticks: 0
    property bool captured: false
    FloatingWindow {
        id: window
        visible:true
        implicitWidth:380;implicitHeight:160
        Rectangle {
            id:scene;anchors.fill:parent;color:"#241b30"
            NetworkHashText {
                id: label; x:12;y:10;width:350;height:25
                text:"SIGNAL 75% • RX LINK 144 Mbps";color:Colors.green;percentageColor:Colors.magenta
                font.pixelSize:15;telemetry:true;elide:Text.ElideRight
            }
            NetworkHashText {
                id: whiteLabel;x:12;y:48;width:350;height:25
                text:"EXACT <SSID> & literal name";color:Colors.white;font.pixelSize:15
            }
            NetworkHashText {
                id: orangeLabel;x:12;y:83;width:350;height:25
                text:"ORANGE STATE";color:Colors.orange;font.pixelSize:15
            }
        }
    }
    Timer {interval:300;repeat:true;running:true;onTriggered:{
        if(++h.ticks>15){console.error("NETWORK_HASH_FAIL timeout");Qt.exit(1);return;}
        if(h.captured)return;
        if(h.ticks<3)return;
        if((Quickshell.env("PA_EXPECT_RHI")==="1"&&!label.glowReady)||label.face.documentSelectionValue!==label.text||label.face.text.indexOf(String(Colors.magenta))<0||label.face.text.indexOf(String(Colors.white))<0||label.runs(true).indexOf(String(Colors.cyan))<0||whiteLabel.face.text!==whiteLabel.text||whiteLabel.halo(Colors.white)!==Colors.cyan){console.error("NETWORK_HASH_FAIL color/raw mapping");Qt.exit(1);return;}
        h.captured=scene.grabToImage(function(image){if(!image.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/network-hash.png")){Qt.exit(1);return}console.info("NETWORK_HASH_PASS",label.glowReady,label.face.contentWidth);Qt.quit()});
    }}
}
