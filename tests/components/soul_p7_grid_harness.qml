import QtQuick
import QtQuick.Window
import "../../widgets" as W
Window{
    id:root;width:1400;height:900;visible:true;color:"#14101f"
    W.SoulArtboardDraft{id:doc}
    W.SoulLayoutDraft{id:layout}
    W.SoulWorkspace{id:work;anchors.fill:parent;draft:layout;artboardDraft:doc;canvasArchive:null;editorOpen:false;artboardOpen:false;helpOpen:false}
    function setRail(width){return layout.setExtent("left-inner",width);}
    function prepare(){
        if(layout.paneOneActiveButton!=="1:1")layout.togglePaneButton(1,1);
        return layout.setPaneExtent(7,142);
    }
    function state(){return JSON.stringify({thickness:layout.activeStroke.thickness,group:layout.paneGroup(7),placingKind:work.placingKind,preview:work.placementPreview});}
}
