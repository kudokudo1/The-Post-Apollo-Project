import QtQuick
import QtQuick.Window
import "../../widgets" as Soul
Window{
    id:root
    width:1000;height:760;visible:true;color:"#14101f"
    readonly property int pixels:doc.activeRegion?.pixels??0
    readonly property bool selecting:!!doc.pendingLasso
    readonly property string selectionOperation:doc.regionOperation
    readonly property string gestureOperation:doc.pendingLasso?.operation??""
    readonly property bool hasRegion:!!doc.activeRegion
    readonly property string artwork:JSON.stringify(doc.boards)
    readonly property string maskSnapshot:JSON.stringify(doc.activeRegion)
    readonly property int marks:doc.selectedLayer(doc.selectedBoard).content.length
    function fillSelection(x,y){return doc.bucket(null,doc.boardWidth(doc.selectedBoard),doc.boardHeight(doc.selectedBoard),x,y,"#ff00ff",100);}
    function addLayer(){return doc.addLayer();}
    function chooseLayer(id){return doc.selectLayer(id);}
    function syntheticWand(){const w=doc.boardWidth(doc.selectedBoard),h=doc.boardHeight(doc.selectedBoard);return doc.acceptWand(new Uint8Array(w*h*4),w,h,0,0);}
    function baseline(operation){doc.regionOperation=operation;}
    function contains(x,y){return doc.activeRegion?.runs.some(r=>r.y===y&&x>=r.x&&x<r.x+r.w)??false;}
    Soul.SoulArtboardDraft{id:doc}
    Soul.SoulLayoutDraft{id:layout}
    Soul.SoulWorkspace{
        id:space;anchors.fill:parent;draft:layout;artboardDraft:doc;canvasArchive:null
        editorOpen:false;artboardOpen:false;helpOpen:false
        TextInput{id:inside;objectName:"lassoNativeText";x:5;y:5;width:70;height:20;z:200;color:"white";text:"local"}
    }
    Component.onCompleted:{doc.resizeSelected(240);doc.setGuideOpacity(0);layout.togglePaneButton(2,0);}
}
