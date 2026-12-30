import QtQuick
import QtQuick.Window
import "../../widgets" as Soul
Window{
    id:root
    width:300;height:120;visible:true;color:"#160e19"
    property bool opened:false
    property real railHeight:34
    Soul.SoulLayoutDraft{id:draft}
    property bool helpClicked:false
    readonly property string currentLayout:draft.layoutSnapshotText
    function restoreLegacyBack(){
        const old=draft.snapshotLayout();
        old.placements["upper-1"]=old.placements["upper-1"].filter(id=>id!=="help");
        old.placements["upper-2"]=["back","help"];old.visibility["upper-2"]=true;
        return draft.applyLayout(old);
    }
    Soul.SoulLayoutRail{
        x:10;y:root.railHeight+16;width:280;height:draft.visibleRail("upper-2")?24:0;visible:height>0;railId:"upper-2";draft:draft
        onToolRequested:id=>{if(id==="help")root.helpClicked=true;}
    }
    Soul.SoulLayoutRail{
        id:rail
        x:10;y:10;width:280;height:root.railHeight;railId:"upper-1";draft:draft
        activeToolIds:root.opened?["artboard"]:[]
        onToolRequested:id=>{if(id==="artboard")root.opened=!root.opened;}
    }
}
