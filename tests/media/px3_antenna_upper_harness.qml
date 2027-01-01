import QtQuick
import QtQuick.Window
import "../../widgets" as W
Window {
    width:460;height:220;visible:true;color:"#090909"
    Item {
        id: combined;objectName:"joined"; x:16;y:16;width:40;height:64;scale:3;transformOrigin:Item.TopLeft
        W.MediaDeckPx3AntennaHardware {id:fixed;objectName:"actualFixed";anchors.fill:parent;part:"fixed"}
        W.MediaDeckPx3AntennaHardware {id:plug;objectName:"actualPlug";anchors.fill:parent;part:"plug"}
        Item {
            x:fixed.mastHingeX-3.75;y:fixed.mastHingeY-55;width:7.5;height:55
            W.MediaDeckPx3AntennaHardware {anchors.fill:parent;part:"shaft"}
        }
        Rectangle {
            x:fixed.mastHingeX-3.25;y:fixed.mastHingeY-3.25;width:6.5;height:6.5;radius:3.25
            color:"#CBC2CE";border.color:"#807386"
        }
    }
    Item {
        objectName:"fixedOnly";x:170;y:16;width:40;height:64;scale:3;transformOrigin:Item.TopLeft
        W.MediaDeckPx3AntennaHardware {anchors.fill:parent;part:"fixed"}
    }
    Item {
        objectName:"plugOnly";x:320;y:16;width:40;height:64;scale:3;transformOrigin:Item.TopLeft
        W.MediaDeckPx3AntennaHardware {anchors.fill:parent;part:"plug"}
    }
}
