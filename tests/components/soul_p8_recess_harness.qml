import QtQuick
import QtQuick.Window
import "../../widgets" as W
Window{
    id:root;width:1400;height:900;visible:true;color:"#58465f"
    W.SoulArtboardDraft{id:doc}
    W.SoulLayoutDraft{id:layout}
    W.SoulWorkspace{id:work;objectName:"testSoulWorkspace";anchors.fill:parent;draft:layout;artboardDraft:doc;canvasArchive:null;editorOpen:false;artboardOpen:false;helpOpen:false}
    function prepare(){
        layout.setExtent("left-inner",180);layout.setExtent("right-inner",210);
        layout.setPaneExtent(3,170);layout.setPaneExtent(8,92);
        layout.selectOpeningPencil();layout.setStroke("1:1","thickness",10);layout.setStroke("1:1","opacity",100);return layout.colorDraft.selectHex("#ff0000");
    }
    function compact(){return layout.setExtent("left-inner",120);}
    function hidePreview(){return layout.setPaneVisible(8,false);}
    function showPreview(){return layout.setPaneVisible(8,true);}
    function cuts(){return JSON.stringify(work.backdropCutouts);}
    function blackInk(){return layout.colorDraft.selectHex("#000000");}
}
