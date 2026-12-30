import QtQuick
import QtQuick.Window
import "../../widgets" as Soul
Window{
    id:root;width:800;height:480;visible:true;color:"#14101f"
    Soul.SoulArtboardDraft{id:artwork}
    Soul.SoulLayoutDraft{id:layout}
    readonly property alias draft:layout
    readonly property alias preview:pane
    property var sampleStars:[]
    property string receiptKey:"exact"
    property string currentKey:"exact"
    Item{id:view;visible:false;property var doc:artwork;readonly property var guideStars:root.sampleStars;readonly property string guideReceiptKey:root.receiptKey;readonly property string guideCurrentKey:root.currentKey;property var guideBodies:[];property var guideIss:null}
    Soul.SoulPaneEightBrushPreview{id:pane;objectName:"p8DirectPreview";x:5;y:5;width:320;height:110;draft:layout;viewport:view}
    Soul.SoulArtworkPaintCanvas{id:reference;objectName:"referenceDab";x:5;y:130;width:100;height:100;scale:1;marks:[{kind:"stroke",tool:"brush",color:"#ff0000",width:20,opacity:100,points:[[50,50]],brush:{hardness:4,density:100}}]}
    Soul.SoulPaneStack{id:leftRail;objectName:"p8TestLeftRail";x:360;y:0;width:180;height:480;draft:layout;railId:"left-inner";horizontal:false;navigatorViewport:view}
    Soul.SoulPaneStack{id:rightRail;objectName:"p8TestRightRail";x:560;y:0;width:180;height:480;draft:layout;railId:"right-inner";horizontal:false;navigatorViewport:view}
    function layoutState(){return layout.layoutSnapshotText;}
    function layoutRestore(text){return layout.applyLayout(JSON.parse(text));}
    function movePreview(){return layout.movePane(8,"right-inner",1)&&layout.setPaneExtent(8,70)&&layout.toggleBoundaryLock(layout.paneEndBoundaryKey(8));}
    function hidePreview(){return layout.setPaneVisible(8,false);}
    function brush(hex,w,hardness,density,opacity){
        if(layout.paneOneActiveButton!=="1:2")layout.togglePaneButton(1,2);
        return layout.colorDraft.selectHex(hex)&&layout.setStroke("1:2","thickness",w)&&layout.setStroke("1:2","opacity",opacity)&&layout.setBrushHardness(hardness)&&layout.setBrushDensity(density);
    }
    function setSize(w,h){pane.width=w;pane.height=h;}
    function setGuide(mode){return artwork.setSkyGuide(mode,0,0,"2026-12-30T12:00:00");}
    function setGuideCoverage(value){return artwork.setGuideOpacity(value);}
    function state(){return JSON.stringify(artwork.exportSnapshot(artwork.selectedId));}
    function setStabilizer(value){return layout.setStabilizer("1:2",value);}
    function setSoftEdge(value){return layout.setSoftEdge("1:2",value,artwork.selectedLayer(artwork.selectedBoard));}
    function pixel(){return layout.togglePixelBrush()&&layout.setStroke("pixel","thickness",3)&&layout.colorDraft.selectHex("#00ff00");}
    function selectEraser(){return layout.togglePaneButton(1,3);}
}
