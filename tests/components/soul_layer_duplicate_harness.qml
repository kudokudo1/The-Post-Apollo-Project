import QtQuick
import QtQuick.Window
import "../../widgets" as W
Window{
    id:root;width:1120;height:790;visible:true;color:"#14101f"
    W.SoulArtboardDraft{id:doc}
    W.SoulLayoutDraft{id:layout}
    W.SoulWorkspace{id:work;anchors.fill:parent;draft:layout;artboardDraft:doc;canvasArchive:null;editorOpen:false;artboardOpen:false;helpOpen:false}
    W.SoulArtworkSampler{id:sampler;onCompleted:(token,rgba,w,h)=>root.sampleBytes=rgba;onRefused:(token,reason)=>root.sampleError=reason}
    property var sampleBytes:null
    property string sampleError:""
    function rect(x,y,w,h){return Array.from({length:h},(_,i)=>({x:x,y:y+i,w:w}));}
    function state(){const b=doc.selectedBoard;return JSON.stringify({layers:doc.layerList(b),selected:b.selectedLayerId,selectedFolder:b.selectedFolderId??"",folders:doc.folders(b),nextFolder:b.nextLayerFolderId??1,nextId:b.nextLayerId,nextText:b.nextTextId??1,clip:doc.layerList(b).map(l=>doc.layerClipResolved(b,l)),notice:doc.notice,history:doc.historyTimeline().rows});}
    function prep(){layout.setExtent("right-inner",240);layout.setPaneExtent(6,600);return doc.commitRegion(rect(10,10,80,80),{kind:"solid",color:"#ff0000",opacity:100})&&doc.addRasterLayer()&&doc.commitRegion(rect(20,20,45,45),{kind:"solid",color:"#0000ff",opacity:75});}
    function decorate(){
        const b=doc.selectedBoard,l=doc.selectedLayer(b),id=l.id;
        const style={version:2,colorOverlay:{enabled:true,color:"#00ff00",opacity:40},outline:{enabled:true,color:"#ffffff",opacity:60,size:2}};
        return doc.toggleProtectAlpha()&&doc.setLayerOpacity(id,57)&&doc.setLayerBlend(id,"multiply")&&doc.setLayerTag(id,"blue")&&doc.setLayerStyle(b.id,id,null,style)&&doc.toggleLayerMask()&&doc.beginStroke(25,25,"#ffffff",12,100,"pencil")&&doc.appendStroke(40,40)&&doc.commitStroke()&&doc.toggleLayerMask()&&doc.toggleLayerClip()&&doc.toggleLayerMerge("layer-1")&&doc.toggleLayerMerge(id)&&doc.toggleLayerLink();
    }
    function rawSample(id){sampleBytes=null;sampleError="";const b=doc.selectedBoard,l=doc.layerList(b).find(v=>v.id===id);if(!l)return false;const raw=Object.assign({},l,{visible:true,opacity:100,blendMode:"normal",folderId:""});delete raw.clipBaseId;return sampler.start(1,b,[raw],120,120,false);}
    function newAdjustmentBoard(){const meta={dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:null};return doc.spawnCanvas(480,360,120,120,meta,"Adjustment duplicate")&&doc.commitRegion(rect(10,10,80,80),{kind:"solid",color:"#ff0000",opacity:100});}
    function adjustment(){if(!doc.addAdjustmentLayer())return false;const b=doc.selectedBoard,l=doc.selectedLayer(b);return doc.setAdjustment(b.id,l.id,l.adjustment,Object.assign({},l.adjustment,{hue:120}));}
    function fullSample(){sampleBytes=null;sampleError="";const b=doc.selectedBoard;return sampler.start(2,b,doc.layerList(b),120,120,true);}
    function folder(){return doc.createFolder();}
    function select(id){return doc.selectLayer(id);}
    function lock(id,on){return doc.setLayerLocked(id,on);}
    function vectorText(){return doc.addVectorLayer()&&doc.placeText(25,25,{tool:"text",text:"Twin",size:14,width:40,height:30,align:"left",ink:{hex:"#123456",alpha:255},fill:null,opacity:100});}
    function coverage(){return doc.addCoverageLayer(8)&&doc.commitRegion(rect(70,70,20,20),{kind:"solid",color:"#404040",opacity:100});}
    function tintHide(){const id=doc.selectedBoard.selectedLayerId;return doc.setCoverageTint(id,"#fa1234")&&doc.setLayerVisible(id,false);}
    property string sourceFolder:""
    property string sourceNested:""
    function deepFixture(){
        const meta={dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:null};
        if(!doc.spawnCanvas(480,360,120,120,meta,"Deep folder duplicate")||!doc.createFolder())return false;
        sourceFolder=doc.selectedBoard.selectedFolderId;
        if(!doc.renameFolder(sourceFolder,"Original folder")||!doc.addLayer()||!doc.commitRegion(rect(10,10,70,70),{kind:"solid",color:"#ff0000",opacity:100})||!doc.addLayer()||!doc.commitRegion(rect(20,20,50,50),{kind:"solid",color:"#0000ff",opacity:75})||!doc.toggleLayerClip())return false;
        if(!doc.toggleLayerMask()||!doc.beginStroke(25,25,"#000000",12,100,"pencil")||!doc.appendStroke(35,35)||!doc.commitStroke()||!doc.toggleLayerMask())return false;
        if(!doc.createFolder())return false;sourceNested=doc.selectedBoard.selectedFolderId;
        if(!doc.renameFolder(sourceNested,"Nested text")||!vectorText()||!doc.setLayerVisible(doc.selectedBoard.selectedLayerId,false)||!doc.toggleFolder(sourceNested))return false;
        return doc.selectFolder(sourceFolder)&&doc.setFolderOpacity(sourceFolder,80);
    }
    function folderVisible(id,on){return doc.setFolderVisible(id,on);}
    function folderLocked(id,on){return doc.setFolderLocked(id,on);}
    function snapshot(){return JSON.stringify(doc.exportSnapshot(doc.selectedId));}
    function reopen(entry){return doc.openArchived(JSON.parse(entry),{});}
}
