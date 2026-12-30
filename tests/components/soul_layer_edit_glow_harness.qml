import QtQuick
import QtQuick.Window
import "../../widgets" as Soul
Window {
    id:root
    width:500;height:850;visible:true;color:"#160e19"
    property int paneWidth:106
    readonly property int layerCount:documentOwner.layerList(documentOwner.selectedBoard).length
    readonly property bool selectedLocked:documentOwner.selectedLayer(documentOwner.selectedBoard).locked===true
    readonly property string selectedStorageType:documentOwner.selectedLayer(documentOwner.selectedBoard).storageType??""
    readonly property int selectedMarkCount:documentOwner.selectedLayer(documentOwner.selectedBoard).content.length
    function drawMark(){return documentOwner.beginStroke(10,10,"#ff00ff",4,100,"pencil")&&documentOwner.appendStroke(20,20)&&documentOwner.commitStroke();}
    function undoDelete(){return documentOwner.undoStroke();}
    Soul.SoulLayoutDraft{id:draft}
    Soul.SoulArtboardDraft{id:documentOwner}
    // Actual document owner with an inert presentation adapter; no Sky helper needed in bare Qt.
    Item{id:view;visible:false;property var doc:documentOwner;property var guideStars:[]}
    Soul.SoulPaneSixModeOne{
        id:pane
        x:20;y:18;width:root.paneWidth;height:root.height-36
        draft:draft;viewport:view
    }
    Component.onCompleted:{documentOwner.renameLayer("layer-1","An intentionally long layer label for ellipsis");documentOwner.addLayer();}
}
