import QtQuick
import QtQuick.Window
import "../../widgets" as Soul
Window{
    id:root;width:940;height:450;visible:true;color:"#14101f"
    Soul.SoulArtboardDraft{id:art;onPrintStackRequested:r=>root.stackRequest=JSON.stringify(r)}
    Soul.SoulLayoutDraft{id:layout}
    readonly property var currentPrint:art.printMark(art.selectedBoard)
    readonly property string boardId:art.selectedId
    readonly property bool pending:!!art.pendingPrint
    readonly property var timeline:art.historyTimeline()
    property string captured:""
    property string stackRequest:""
    readonly property var stackLayers:art.selectedBoard?.layers??[]
    readonly property var composite:art.printComposite()
    function beginStack(action,id,value){stackRequest="";return art.requestPrintStack(action,id,value??null);}
    function stackStroke(serial,value){stackRequest="";const p=art.pendingPrint;return p?.serial===serial&&art.requestPrintStack("stroke",p.layerId,value,p);}
    function finishStack(serial,result){return art.finishPrintStack(serial,JSON.parse(result));}
    readonly property string stackNotice:art.notice
    function selectLayer(id){return art.selectLayer(id);}
    function snapshot(){return JSON.stringify(art.exportSnapshot(art.selectedId));}
    function reopen(entry,paths){return art.openArchived(JSON.parse(entry),JSON.parse(paths));}
    property bool stackDemo:false
    Loader{x:680;y:0;width:250;height:430;active:root.stackDemo;sourceComponent:Soul.SoulPaneSixModeOne{draft:layout;viewport:view}}

    function createTiled(mark,source){return createPrint(JSON.parse(mark),JSON.parse(source));}
    function finishTiled(serial,expected,value,source){return finish(serial,JSON.parse(expected),JSON.parse(value),JSON.parse(source));}
    function createPrint(mark,source){return art.createPrintCanvas(mark,source,60,60,{dpi:mark.cmyk.dpi,colorExpression:"CMYK",unit:"px",project:1,paperColor:null},"Print Stroke");}
    function prepare(tool,opacity){
        const pick=tool==="eraser"?3:tool==="brush"?2:tool==="pen"?0:1;
        if(layout.paneOneActiveButton!=="1:"+pick)layout.togglePaneButton(1,pick);
        layout.setStroke(layout.activeStrokeKey,"thickness",8);layout.setStroke(layout.activeStrokeKey,"opacity",opacity);
        if(tool==="brush"){layout.brushHardness=1;layout.brushDensity=100;layout.setStabilizer(layout.activeStrokeKey,20);}
        view.zoomCenter(2);view.centerSelected();captured="";return true;
    }
    function ink(c,m,y,k){const i=layout.colorDraft;return i.setCmykChannel(art.selectedId,"c",c)&&i.setCmykChannel(art.selectedId,"m",m)&&i.setCmykChannel(art.selectedId,"y",y)&&i.setCmykChannel(art.selectedId,"k",k);}
    function finish(serial,expected,value,source){return art.finishPrintStroke(serial,art.selectedId,expected,value,source);}
    function undo(){return view.undoEdit();}
    function redo(){return view.redoEdit();}
    function cancel(){return view.cancelPrintCapture();}
    Soul.SoulArtboardViewport{id:view;anchors.left:parent.left;anchors.top:parent.top;width:420;height:350;doc:art;drawingTools:layout;onPrintStrokeCoverage:(r,c)=>root.captured=JSON.stringify({receipt:r,coverage:c})}
    Soul.SoulPaneThreeColorWheel{x:430;y:0;width:240;height:300;draft:layout.colorDraft;guideViewport:view}
}
