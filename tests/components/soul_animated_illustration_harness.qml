import QtQuick
import QtQuick.Window
import "../../widgets" as W
Window{
    id:root;width:1400;height:900;visible:true;color:"#14101f"
    W.SoulArtboardDraft{id:documentOwner}
    W.SoulLayoutDraft{id:layout}
    W.SoulArtboardViewport{id:work;objectName:"soulWorkspaceViewport";anchors.fill:parent;anchors.topMargin:32;doc:documentOwner;drawingTools:layout}
    W.SoulAnimationCelStrip{anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right;height:28;doc:documentOwner;visible:documentOwner.animationCelIds.length>0}
    W.SoulArtworkSampler{id:sampler;onCompleted:(token,rgba,w,h)=>root.editorBytes=rgba;onRefused:(token,reason)=>root.error=reason}
    W.SoulCanvasExportCapture{id:exporter;onTileReady:tile=>root.exportTile=tile;onRefused:reason=>root.error=reason}
    property var editorBytes:null
    property var exportTile:null
    property string error:""
    function walk(i,n){if(i.objectName===n)return i;for(const c of i.children){const v=walk(c,n);if(v)return v;}return null;}
    function point(x,y){const b=documentOwner.selectedBoard,v=walk(work,"soulWorkspaceViewport"),p=v.screenAt(b.x+x,b.y+y);return v.mapToItem(root.contentItem,p.x,p.y);}
    function rect(x,y,w,h){return Array.from({length:h},(_,i)=>({x:x,y:y+i,w:w}));}
    function fill(runs,color,opacity=100){return documentOwner.commitRegion(runs,{kind:"solid",color:color,opacity:opacity});}
    function state(){const b=documentOwner.selectedBoard;return JSON.stringify({layers:documentOwner.layerList(b),rows:documentOwner.layerRows(b).map(r=>r.id),selected:b.selectedLayerId,selectedFolder:b.selectedFolderId??"",folders:documentOwner.folders(b),pending:documentOwner.pendingStroke!==null,tool:layout.paneOneActiveButton,brushActive:walk(work,"soulWorkspaceViewport").brushActive,notice:documentOwner.notice});}
    property bool opened:true
    Loader{anchors.centerIn:parent;width:620;height:820;z:100;active:root.opened
        sourceComponent:W.SoulCanvasNewDialog{doc:documentOwner;canvas:root.walk(work,"soulWorkspaceViewport");onCreated:{root.opened=false;root.walk(work,"soulWorkspaceViewport").centerSelected()}onCanceled:root.opened=false}
    }
    function animation(){return JSON.stringify({animation:documentOwner.selectedBoard.animation,selected:documentOwner.selectedBoard.selectedLayerId,layers:documentOwner.layerList(documentOwner.selectedBoard),notice:documentOwner.notice});}
    function sample(){editorBytes=null;error="";let b=documentOwner.selectedBoard;return sampler.start(1,b,documentOwner.layerList(b),b.width,b.height,true);}
    function pigment(color){return fill(rect(10,10,15,15),color);}
    function snapshot(){return JSON.stringify(documentOwner.exportSnapshot(documentOwner.selectedId));}
    function reopen(v){return documentOwner.openArchived(JSON.parse(v),{});}
    function protectedOperations(){return !documentOwner.setLayerVisible("layer-2",true)&&!documentOwner.deleteLayer("layer-2",true);}
    function choose(id){return documentOwner.selectAnimationCel(id);}
}
