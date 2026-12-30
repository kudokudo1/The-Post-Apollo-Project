import QtQuick
import QtQuick.Window
import "../../widgets" as W
Window {
    id:root;width:1120;height:790;visible:true;color:"#14101f"
    W.SoulArtboardDraft{id:doc}
    W.SoulLayoutDraft{id:layout}
    W.SoulWorkspace{id:work;anchors.fill:parent;draft:layout;artboardDraft:doc;canvasArchive:null;editorOpen:false;artboardOpen:false;helpOpen:false
        TextInput{objectName:"mergeText";x:400;y:35;width:130;height:24;z:100;color:"white";text:"abc"}
    }
    function walk(i,name){if(i.objectName===name)return i;for(const c of i.children){const r=walk(c,name);if(r)return r;}return null;}
    function point(x,y){const v=walk(work,"soulWorkspaceViewport"),b=doc.selectedBoard,p=v.screenAt(b.x+x,b.y+y);return v.mapToItem(root.contentItem,p.x,p.y);}
    function mark(x,y,c){return doc.beginStroke(x,y,c,12,100,"pencil")&&doc.appendStroke(x+18,y)&&doc.commitStroke();}
    function prep(){layout.setExtent("right-inner",240);layout.setPaneExtent(6,600);return true;}
    function pixel(){return layout.togglePixelBrush();}
    function fill(){return doc.commitRegion([{x:10,y:10,w:10}],{kind:"solid",color:"#ff0000",opacity:100});}
    function snapshot(){return JSON.stringify(doc.exportSnapshot(doc.selectedId));}
    function reopen(entry){return doc.openArchived(JSON.parse(entry),{});}
    function state(){return JSON.stringify({notice:doc.notice,tool:layout.paneOneActiveButton,hex:layout.colorDraft.selectedHex,alpha:layout.colorDraft.selectedAlpha,selected:doc.selectedBoard.selectedLayerId,layers:doc.layerList(doc.selectedBoard),folders:doc.folders(doc.selectedBoard),mergeSelection:doc.mergeSelectionIds,nextId:doc.selectedBoard.nextLayerId});}
    function lock(on){return doc.setLayerLocked("layer-2",on);}
    function select(id){return doc.selectLayer(id);}
    function addVisible(){return doc.addLayer()&&mark(70,75,"#00ff00")&&doc.createFolderForSelectedLayer()&&doc.setFolderOpacity(doc.selectedLayer(doc.selectedBoard).folderId,50);}
    function addHidden(){return doc.addLayer()&&mark(50,80,"#ff00ff")&&doc.setLayerVisible(doc.selectedLayer(doc.selectedBoard).id,false);}
    function layerMergeSelect(id){return doc.toggleLayerMerge(id);}
}
