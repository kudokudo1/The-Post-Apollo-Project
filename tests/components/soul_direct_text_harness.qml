import QtQuick
import QtQuick.Window
import "../../widgets" as Soul
Window{
    id:root;width:800;height:600;visible:true;color:"#14101f"
    Soul.SoulArtboardDraft{id:art}
    Soul.SoulLayoutDraft{id:layout}
    Soul.SoulArtboardViewport{id:view;anchors.fill:parent;doc:art;drawingTools:layout}
    readonly property string boardId:art.selectedId
    readonly property var layers:art.selectedBoard.layers
    readonly property var currentText:art.selectedLayer(art.selectedBoard)?.content?.[0]??null
    readonly property bool pending:!!view.inlineText
    readonly property var session:view.inlineText
    readonly property bool guarded:view.inlineText&&layout.textDraft.inlineActive
    function createBoard(){return art.spawnCanvas(40,40,320,260,{dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:null},"Text witness");}
    function inkExisting(){return art.beginStroke(5,5,"#1122ff",3,100,"pencil")&&art.appendStroke(12,5)&&art.commitStroke();}
    function prepare(){layout.colorDraft.selectHex("#ff1234");if(layout.paneOneActiveButton!=="3:2")layout.togglePaneButton(3,2);view.zoomCenter(2);view.centerSelected();}
    function rotate(){return view.rotateView();}
    function undo(){return view.undoEdit();}
    function redo(){return view.redoEdit();}
    function snapshot(){return JSON.stringify(art.exportSnapshot(art.selectedId));}
    function reopen(entry,paths){return art.openArchived(JSON.parse(entry),JSON.parse(paths));}
}
