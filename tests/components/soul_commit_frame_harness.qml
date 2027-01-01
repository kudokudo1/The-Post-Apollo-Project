import QtQuick
import QtQuick.Window
import "../../widgets" as Soul
Window {
    id:root
    readonly property string boardId:doc.selectedId
    width:660;height:460;visible:true;color:"#14101f"
    property alias doc:doc
    property alias view:view
    property alias layout:layout
    readonly property int marks:doc.selectedLayer(doc.selectedBoard).content.length
    readonly property bool pending:!!doc.pendingStroke||!!doc.pendingRaster
    Soul.SoulArtboardDraft{id:doc}
    Soul.SoulLayoutDraft{id:layout}
    Soul.SoulArtboardViewport{id:view;width:500;height:460;doc:doc;drawingTools:layout}
    Soul.SoulArtboardLayerContent{x:520;y:10;width:120;height:120;board:doc.selectedBoard;layers:doc.layerList(board);zoom:1;objectPrefix:"commitMirror";pendingStroke:doc.pendingStroke;pendingGradient:doc.pendingGradient}
    function setup(){
        doc.setDocumentExtent("width",8000);doc.setDocumentExtent("height",8000);
        const rec={kind:"image",sha256:"9c34d5e3dd8d9bc47c7bc83a6ba6f76c3c35dcee958b0811f4f5551e92c9166d",width:120,height:120};
        if(!doc.importImage(rec,Qt.resolvedUrl("../fixtures/soul-lasso-zoom-marker.png").toString(),3800,3800,"Commit marker")||!doc.addLayer())return false;
        if(!doc.beginStroke(65,60,"#00ff00",16,100,"pen")||!doc.appendStroke(85,60)||!doc.commitStroke())return false;
        doc.setGuideOpacity(0);view.zoomCenter(2.5);view.centerSelected();
        layout.togglePaneButton(1,1);layout.colorDraft.editHsv(1/6,1,1);return true;
    }
    function screenAt(x,y){const b=doc.selectedBoard;return view.screenAt(b.x+x,b.y+y);}
    function blend(){return doc.setLayerBlend(doc.selectedLayer(doc.selectedBoard).id,"multiply");}
    function raster(){return doc.addRasterLayer();}
    function rotate(){return view.rotateView();}
    property string originalId:""
    property string emptyId:""
    function undo(){return doc.undoEdit();}
    function redo(){return doc.redoEdit();}
    function newBlank(){originalId=doc.selectedId;const ok=doc.spawn(3800,3800,120,"Blank");emptyId=doc.selectedId;view.centerSelected();return ok&&doc.setLayerBlend(doc.selectedLayer(doc.selectedBoard).id,"multiply");}
    function reopenBlank(){const ok=doc.select(emptyId);view.centerSelected();return ok;}
    function reopenOriginal(){const ok=doc.select(originalId);view.centerSelected();return ok;}
}
