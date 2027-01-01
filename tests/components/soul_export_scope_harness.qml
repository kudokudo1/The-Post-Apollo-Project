import QtQuick
import QtQuick.Window
import "../../widgets" as W
import "../../widgets/SoulExportScopePolicy.js" as Scope
Window{
    id:root;width:1400;height:900;visible:true;color:"#14101f"
    W.SoulArtboardDraft{id:doc}
    W.SoulLayoutDraft{id:layout}
    W.SoulWorkspace{id:work;anchors.fill:parent;draft:layout;artboardDraft:doc;canvasArchive:null;editorOpen:false;artboardOpen:false;helpOpen:false}
    W.SoulCanvasExportCapture{id:capture;onTileReady:tile=>{root.tiles=root.tiles.concat([tile]);};onCompleted:root.complete=true;onRefused:reason=>root.failure=reason}
    property var tiles:[]
    property bool complete:false
    property string failure:""
    property var single:null
    property var multiple:null
    property string firstId:""
    property string secondId:""
    function rect(x,y,w,h){return Array.from({length:h},(_,i)=>({x:x,y:y+i,w:w}));}
    function pigment(x,y,w,h,c){return doc.commitRegion(rect(x,y,w,h),{kind:"solid",color:c,opacity:100});}
    function prepare(){
        layout.setExtent("right-inner",250);layout.setPaneExtent(6,640);
        const meta={dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:"#ffffff"};
        if(!doc.spawnCanvas(400,300,64,64,meta,"A")||!pigment(10,10,30,30,"#ff0000")||!doc.createFolderForSelectedLayer())return false;
        firstId=doc.selectedId;const folder=doc.selectedLayer(doc.selectedBoard).folderId;
        if(!doc.setFolderOpacity(folder,50)||!doc.setLayerOpacity("layer-1",50)||!doc.addLayer()||!pigment(5,5,50,50,"#0000ff")||!doc.setLayerOpacity("layer-2",50))return false;
        return true;
    }
    function captureSelected(){const b=doc.selectedBoard,l=doc.selectedLayer(b);single=Scope.singleLayer(b,l?.id??"");return single.ok;}
    function startSingle(){tiles=[];complete=false;failure="";return capture.startScope(single);}
    function clip(){return doc.toggleLayerClip();}
    function markMask(id,x,y){return doc.selectLayer(id)&&doc.toggleLayerMask()&&doc.beginStroke(x,y,"#000000",8,100,"pen")&&doc.commitStroke()&&doc.toggleLayerMask();}
    function showLayer(id,v){return doc.setLayerVisible(id,v);}
    function select(id){return doc.selectLayer(id);}
    function newPage(){const meta={dpi:300,colorExpression:"RGB",unit:"px",project:1,paperColor:"#ffffff"};if(!doc.spawnCanvas(520,400,80,48,meta,"B")||!pigment(12,12,25,20,"#00ff00"))return false;secondId=doc.selectedId;return true;}
    function snapshotPages(){multiple=Scope.pages(doc,[secondId,firstId]);return multiple.ok;}
    function startPage(index){tiles=[];complete=false;failure="";return capture.startScope(multiple.pages[index]);}
    function mutatePage(){return pigment(12,12,25,20,"#ffff00");}
    function seam(){const meta={dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:null};return doc.spawnCanvas(440,320,540,64,meta,"Wide")&&pigment(500,12,30,20,"#ff0000")&&doc.addLayer()&&pigment(490,12,50,20,"#0000ff")&&doc.toggleLayerClip()&&captureSelected();}
    function state(){const b=doc.selectedBoard;return JSON.stringify({id:doc.selectedId,first:firstId,second:secondId,selected:b.selectedLayerId,single:single?{ok:single.ok,reason:single.reason,layerId:single.layerId,clip:!!single.clipMask,blank:single.transparentClip}:null,pages:multiple?.pages?.map(p=>({id:p.boardId,name:p.name,w:p.width,h:p.height,dpi:p.dpi}))??[],notice:doc.notice});}
}
