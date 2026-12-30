import QtQuick
import QtQuick.Window
import "../../widgets" as Soul
Window{
    id:root;width:500;height:350;visible:true;color:"#14101f"
    Soul.SoulArtboardDraft{id:art}
    Soul.SoulColorDraft{id:ink}
    QtObject{id:viewport;property var doc:art;property var guideStars:[]}
    readonly property var boardRecord:art.selectedBoard
    readonly property var timeline:art.historyTimeline()
    readonly property string boardId:art.selectedId
    readonly property var currentPrint:art.printMark(art.selectedBoard)
    function createPrint(mark,source){return art.createPrintCanvas(mark,source,60,60,{dpi:mark.cmyk.dpi,colorExpression:"CMYK",unit:"px",project:1,paperColor:null},"Print Fixture");}
    function applyPrint(expected,newMark,source){return art.applyPrintEdit(art.selectedId,expected,newMark,source);}
    function attemptsRgb(){return !art.beginStroke(10,10,"#ff0000",10,100,"pencil")&&!art.addVectorLayer()&&!art.toggleLayerMask()&&!art.resizeSelectedDimensions(40,40)&&!art.setTimelapseEnabled(true)&&!art.setLayerBlend("layer-1","multiply");}
    function undo(){return art.undoEdit();}
    function redo(){return art.redoEdit();}
    function snapshot(){return JSON.stringify(art.exportSnapshot(art.selectedId));}
    function openPrint(entry,sources){return art.openArchived(JSON.parse(entry),JSON.parse(sources));}
    function separateRgb(){return art.spawnCanvas(100,100,48,32,{dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:null},"RGB")&&art.beginStroke(10,10,"#ff0000",8,100,"pencil")&&art.commitStroke();}
    Soul.SoulArtboardLayerContent{
        objectPrefix:"printNative";x:0;y:0;width:96;height:64;board:art.selectedBoard;layers:art.layerList(board);zoom:2
    }
    Soul.SoulPaneThreeColorWheel{x:120;y:0;width:240;height:300;draft:ink;guideViewport:viewport}
}
