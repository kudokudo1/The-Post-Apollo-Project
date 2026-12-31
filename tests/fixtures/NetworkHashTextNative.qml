import QtQuick
import Quickshell
import "components"
ShellRoot {
    id: h
    property int ticks: 0
    property bool captured: false
    property int phase:0
    FloatingWindow {
        id: window
        visible:true
        implicitWidth:380;implicitHeight:160
        Rectangle {
            id:scene;anchors.fill:parent;color:"#241b30"
            NetworkHashText {
                id: label; x:12;y:10;width:350;height:25
                text:"SIGNAL 75% • RX LINK // 14.4 Mbps...";color:Colors.green;percentageColor:Colors.magenta
                font.pixelSize:15;telemetry:true;elide:Text.ElideRight
            }
            NetworkHashText {
                id: whiteLabel;x:12;y:48;width:350;height:25;literalText:true
                text:"EXACT <SSID> & literal name";color:Colors.white;font.pixelSize:15
            }
            NetworkHashText {
                id: orangeLabel;x:12;y:83;width:130;height:25
                text:"Fixture.name//literal identifier";literalText:true;color:Colors.orange;font.pixelSize:15;elide:Text.ElideRight
            }
            NetworkHashText {id:protectedLabel;x:12;y:118;width:350;height:25;text:"SSID // abc.def/ghi";literalValues:["abc.def/ghi"];color:Colors.magenta;font.pixelSize:15}
        }
    }
    Timer {interval:300;repeat:true;running:true;onTriggered:{
        if(++h.ticks>15){console.error("NETWORK_HASH_FAIL timeout");Qt.exit(1);return;}
        if(h.captured)return;
        if(h.ticks<3)return;
        if(h.phase===1){h.captured=true;orangeLabel.grabToImage(img=>{if(!img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/network-ellipsis.png")){Qt.exit(1);return;}orangeLabel.glowEnabled=false;h.captured=false;h.phase=2;});return;}
        if(h.phase===2){h.captured=true;orangeLabel.grabToImage(img=>{if(!img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/network-ellipsis-no-glow.png")){Qt.exit(1);return;}label.glowEnabled=false;h.captured=false;h.phase=3;});return;}
        if(h.phase===3){h.captured=true;label.grabToImage(img=>{if(!img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/network-notation-no-glow.png")){Qt.exit(1);return;}console.info("NETWORK_HASH_PASS",label.face.contentWidth);Qt.quit();});return;}
        if((Quickshell.env("PA_EXPECT_RHI")==="1"&&!label.glowReady)||label.face.documentSelectionValue!==label.text||label.face.text.indexOf(String(Colors.magenta))<0||label.face.text.indexOf(String(Colors.white))<0||label.runs(true).indexOf(String(Colors.cyan))<0||whiteLabel.face.text!==whiteLabel.text||whiteLabel.halo(Colors.white)!==Colors.cyan||!label.face.text.includes('<font color="'+String(Colors.white)+'">//</font>')||!label.face.text.includes('<font color="'+String(Colors.white)+'">.</font>')||!label.face.text.includes('<font color="'+String(Colors.white)+'">...</font>')||!orangeLabel.renderedPlain.endsWith("…")||orangeLabel.face.truncated||!orangeLabel.face.text.endsWith('<font color="'+String(Colors.white)+'">…</font>')||!orangeLabel.runs(true).endsWith('<font color="'+String(Colors.cyan)+'">…</font>')||orangeLabel.face.documentSelectionValue!==orangeLabel.text||!protectedLabel.face.text.includes('<font color="'+String(Colors.magenta)+'"> abc.def/ghi</font>')){console.error("NETWORK_HASH_FAIL color/raw mapping");Qt.exit(1);return;}
        h.captured=scene.grabToImage(function(image){if(!image.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/network-hash.png")){Qt.exit(1);return}label.grabToImage(img=>{if(!img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/network-notation.png")){Qt.exit(1);return;}h.captured=false;h.phase=1;})});
    }}
}
