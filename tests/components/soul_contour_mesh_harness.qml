import QtQuick
import QtQuick.Window
import "../../widgets" as W
Window{
    id:root;width:1120;height:790;visible:true;color:"#14101f"
    W.SoulArtboardDraft{id:doc}
    W.SoulArtboardDraft{id:coldDoc}
    W.SoulLayoutDraft{id:layout}
    W.SoulWorkspace{id:work;anchors.fill:parent;draft:layout;artboardDraft:doc;canvasArchive:null;editorOpen:false;artboardOpen:false;helpOpen:false}
    function prepare(){
        if(!doc.resizeSelectedDimensions(140,90))return false;
        const red=[],green=[];
        for(let y=8;y<48;y++)red.push({x:8,y:y,w:y<36?12:32});
        for(let y=12;y<52;y++)if(y<20||y>=44)green.push({x:56,y:y,w:28});else green.push({x:56,y:y,w:8},{x:76,y:y,w:8});
        return doc.commitRegion(red,{kind:"solid",color:"#ff0000",opacity:100})&&doc.commitRegion(green,{kind:"solid",color:"#00ff00",opacity:100})&&
            doc.beginLasso(1,1)&&doc.appendLasso(100,1)&&doc.appendLasso(100,72)&&doc.appendLasso(1,72)&&doc.finishLasso();
    }
    function state(){
        const d=doc.transformDraft,l=doc.selectedLayer(doc.selectedBoard);
        return JSON.stringify({notice:doc.notice,mesh:d?.mesh??null,nodes:d?.nodes??[],preview:d?.marks??[],marks:l.content,region:doc.activeRegion,document:doc.exportSnapshot(doc.selectedId)});
    }
    function openCold(raw){const entry=JSON.parse(raw);if(!coldDoc.openArchived(entry))return "";return JSON.stringify(coldDoc.selectedLayer(coldDoc.selectedBoard).content);}
    function apply(){return doc.applyTransform();}
    function undo(){return doc.undoEdit();}
    function redo(){return doc.redoEdit();}
    function reset(){return doc.resetMesh();}
    function cancel(){return doc.cancelTransform();}
}
