import QtQuick
import QtQuick.Window
import "../../widgets" as Soul
Window{
    id:root;width:520;height:420;visible:true;color:"#14101f"
    Soul.SoulArtboardDraft{id:art;rgbaTileEnabled:true}
    Soul.SoulLayoutDraft{id:layout}
    readonly property string boardId:art.selectedId
    readonly property var currentMark:art.rgbaTileMark(art.selectedLayer(art.selectedBoard))
    readonly property var layers:art.selectedBoard?.layers??[]
    readonly property bool pending:!!art.pendingRaster
    property string captured:""
    function createBoard(w,h){return art.spawnCanvas(60,60,w,h,{dpi:300,colorExpression:"RGB",unit:"px",project:1,paperColor:null},"RGBA")&&art.addRasterLayer();}
    function addRaster(){return art.addRasterLayer();}
    function selectLayer(id){return art.selectLayer(id);}
    function prepare(){
        if(layout.paneOneActiveButton!=="1:1")layout.togglePaneButton(1,1);
        layout.setStroke(layout.activeStrokeKey,"thickness",8);
        layout.setStroke(layout.activeStrokeKey,"opacity",100);
        view.zoomCenter(2);view.centerSelected();captured="";
    }
    function ink(r,g,b){return layout.colorDraft.sampleRgba(r,g,b,255);}
    function finish(serial,value){return art.finishRgbaTileEdit(serial,JSON.parse(value));}
    function snapshot(){return JSON.stringify(art.exportSnapshot(art.selectedId));}
    function reopen(entry,paths){return art.openArchived(JSON.parse(entry),JSON.parse(paths));}
    function undo(){return view.undoEdit();}
    function redo(){return view.redoEdit();}
    Soul.SoulArtboardViewport{id:view;anchors.fill:parent;doc:art;drawingTools:layout;onRgbaRasterPixels:(r,b,m)=>root.captured=JSON.stringify({receipt:r,rgba:b,mask:m})}
}
