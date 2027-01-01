import QtQuick
import QtQuick.Window
import "../../widgets" as W
Window {
    id:root; width:1120;height:790;visible:true;color:"#14101f"
    W.SoulArtboardDraft{id:doc}
    W.SoulLayoutDraft{id:layout}
    W.SoulWorkspace{id:workspace;anchors.fill:parent;draft:layout;artboardDraft:doc;canvasArchive:null;editorOpen:false;artboardOpen:false;helpOpen:false}
    function setup(pressure,tool="1:2"){
        layout.paneOneActiveButton=tool;layout.setStroke(tool,"thickness",12);layout.setStroke(tool,"opacity",100);
        layout.setBrushHardness(4);layout.setBrushDensity(100);layout.setStabilizer(tool,0);
        layout.colorDraft.selectHex("#ff0000");
        layout.penProfile.pressureEnabled=pressure;layout.penProfile.pressureTarget="both";
        return true;
    }
    function createAnimated(){
        return doc.spawnCanvas(480,360,120,120,{dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:null},"Synthetic cels",null,null,false,null,3);
    }
    function selectCel(index){return doc.selectAnimationCel(index)}
    function state(){
        const b=doc.selectedBoard,l=doc.selectedLayer(b);
        return JSON.stringify({id:b.id,x:b.x,y:b.y,marks:l.content,layer:l.id,layers:b.layers,
            pending:doc.pendingStroke,notice:doc.notice,tool:layout.paneOneActiveButton,penObservation:layout.penProfile.observation,inputKind:layout.penProfile.lastInputKind,
            animation:b.animation??null,pressure:layout.penProfile.pressureEnabled});
    }
    function openTest(){workspace.penOpen=true;layout.penProfile.testMode=true;}
    function closeTest(){workspace.closePen();}
    function undoInk(){return doc.undoEdit();}
}
