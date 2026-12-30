import QtQuick
import QtQuick.Window
import "../../widgets" as Soul
Window{
    id:root
    width:300;height:90;visible:true;color:"#160e19"
    property bool opened:false
    property real railHeight:34
    Soul.SoulLayoutDraft{id:draft}
    Soul.SoulLayoutRail{
        id:rail
        x:10;y:10;width:280;height:root.railHeight;railId:"upper-1";draft:draft
        activeToolIds:root.opened?["artboard"]:[]
        onToolRequested:id=>{if(id==="artboard")root.opened=!root.opened;}
    }
}
