import QtQuick
import QtQuick.Window
import "../../components" as C
Window {
    id:lab;width:1020;height:540;visible:true;color:"#13101f"
    property int requests:0
    property int topOriginX:44
    property int topOriginY:350
    function find(parent,name) {
        if(parent.objectName===name)return parent;
        for(const item of parent.children){const found=find(item,name);if(found)return found;}
        return null;
    }
    readonly property Item ordinaryClose:find(ordinary,"managedHeaderClose")
    readonly property Item moldedClose:find(molded,"managedHeaderClose")
    readonly property Item externalClose:find(outerHost,"managedHeaderClose")
    C.WidgetChrome {
        id:ordinary;objectName:"ordinaryChrome";x:40;y:30;width:440;height:140;widgetName:"Ordinary";headerTop:15
        onCloseRequested:lab.requests++
    }
    C.WidgetChrome {
        id:molded;objectName:"moldedChrome";x:520;y:30;width:440;height:140;widgetName:"Molded";headerTop:15
        headerPlasticMaterial:C.Colors.shelfPlastic
        onCloseRequested:lab.requests++
    }
    Item {id:outerHost;objectName:"outerHost";width:parent.width;height:parent.height;z:5}
    Component {id:topOpener;Rectangle{color:"#45404d"}}
    C.WidgetChrome {
        id:external;objectName:"externalChrome";x:lab.topOriginX;y:lab.topOriginY;width:440;height:140;widgetName:"External";headerTop:15
        headerPlasticMaterial:Object.assign({},C.Colors.shelfPlastic,{
            closeLegendOnChassis:true,closeTopOverhang:18,closeTopHost:outerHost,closeTopOpenerArt:topOpener,
            closeTopPowerInk:true,closeTopOrigin:Qt.point(lab.topOriginX,lab.topOriginY)})
        onCloseRequested:lab.requests++
    }
    function probeCloseGeometry() {
        return [ordinary.closeCapTop,ordinaryClose.mapToItem(ordinary,0,0).y,
            molded.closeCapTop,moldedClose.mapToItem(molded,0,0).y,moldedClose.plasticFaceTop,
            external.closeCapTop,externalClose.plasticFaceTop,external.closeTopHit.x,external.closeTopHit.y,
            external.closeTopHostPoint.x,external.closeTopHostPoint.y,externalClose.x,externalClose.y,
            ordinary.closeTopHostPoint.x,ordinary.closeTopHostPoint.y]
    }
    function resizeExternal(width){external.width=width;}
}
