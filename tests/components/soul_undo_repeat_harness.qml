import QtQuick
import QtQuick.Window
import "../../widgets" as W
Window{
    id:root;width:1120;height:790;visible:true;color:"#14101f"
    W.SoulArtboardDraft{id:doc}
    W.SoulLayoutDraft{id:layout}
    W.SoulWorkspace{
        id:work;anchors.fill:parent;draft:layout;artboardDraft:doc;canvasArchive:null;editorOpen:false;artboardOpen:false;helpOpen:false
        TextInput{objectName:"undoNativeText";x:400;y:35;width:130;height:24;z:100;color:"white";text:"native"}
    }
    function resizeGridBoard(){return doc.resizeSelectedDimensions(140,90);}
    function stroke(y){return doc.beginStroke(25,y,"#ff0000",8,100,"pencil")&&doc.appendStroke(45,y)&&doc.commitStroke();}
    function select(){return doc.beginLasso(15,15)&&doc.appendLasso(70,15)&&doc.appendLasso(70,70)&&doc.appendLasso(15,70)&&doc.finishLasso();}
    function state(){return JSON.stringify({marks:doc.selectedLayer(doc.selectedBoard).content.length,region:doc.activeRegion?.pixels??0,tool:layout.paneOneActiveButton,document:doc.exportSnapshot(doc.selectedId)});}
    function switchViewDocument(){const prior=doc.selectedId;if(!doc.spawn(200,200,100,"Other"))return false;const neutral=!doc.cameraMirrorX&&!doc.cameraMirrorY&&doc.cameraRotation===0;return doc.select(prior)&&neutral;}
    function rebind(){return layout.shortcutDraft.rebind("undo",Qt.Key_H,Qt.ControlModifier);}
    function reset(){return layout.shortcutDraft.resetRow("undo");}
    function rebindRedo(){return layout.shortcutDraft.rebind("redo-primary",Qt.Key_O,Qt.ControlModifier);}
    function rebindZoom(){return layout.shortcutDraft.rebind("zoom-in",Qt.Key_Q,Qt.ControlModifier);}
    function resetZoom(){return layout.shortcutDraft.resetRow("zoom-in");}
    function resetRedo(){return layout.shortcutDraft.resetRow("redo-primary");}
}
