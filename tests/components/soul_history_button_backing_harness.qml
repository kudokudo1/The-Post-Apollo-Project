import QtQuick
import QtQuick.Window
import "../../widgets" as W
Window{
    id:root;width:760;height:420;visible:true;color:"#100c18"
    W.SoulArtboardDraft{id:doc}
    W.SoulLayoutDraft{id:layout}
    W.SoulArtboardViewport{id:view;x:0;y:44;width:500;height:350;doc:doc;drawingTools:layout}
    W.SoulSnapRail{id:rail;x:0;y:0;width:root.width;height:32;draft:layout;viewport:view}
    function makeEdit(){
        if(!doc.selectedBoard&&!doc.spawnCanvas(10,10,200,200,{dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:null},"History"))return false;
        return doc.beginStroke(20,20,"#ff1133",4,100,"pencil")&&doc.appendStroke(45,20)&&doc.commitStroke();
    }
    readonly property bool canUndo:!!doc.nextHistoryEntry(true)
    readonly property bool canRedo:!!doc.nextHistoryEntry(false)
}
