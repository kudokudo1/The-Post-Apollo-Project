import QtQuick
import QtQuick.Window
import "../../widgets"
import "../../widgets/SoulTransparencyPaint.js" as Guide
Window {
 id:root
 width:820;height:480;visible:true;color:"#14101f"
 property alias boardDoc:doc
 property alias controls:pane
 property alias viewport:view
 SoulArtboardDraft{id:doc;objectName:"defaultBoardDoc"}
 SoulLayoutDraft{id:layout}
 SoulArtboardViewport{id:view;x:0;y:0;width:440;height:400;doc:doc}
 SoulPaneFiveNavigator{id:nav;x:450;y:0;width:180;height:180;viewport:view}
 SoulPaneSixModeOne{id:pane;x:450;y:185;width:245;height:280;draft:layout;viewport:view}
 SoulSkyGuideSettings{x:0;y:405;width:420;doc:doc}
 SoulLayerThumbnail{x:700;y:0;width:110;height:100;board:doc.selectedBoard;layerRecord:doc.selectedLayer(board);stars:view.guideStars;prefix:"defaultThumbnail"}
 function newGuide(mode,paper){
    const metadata={dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:paper?"#FFFFFF":null};
    const spec=mode==="checker"?{mode:"checker"}:null;
    if(!doc.spawnCanvas(500,350,300,220,metadata,"New "+mode,spec))return false;
    view.centerSelected();return true;
 }
 function reopenCurrent(id,legacy){const value=doc.exportSnapshot(doc.selectedId);if(legacy)delete value.guideOpacity;return doc.openArchived({ref:{id:id,revision:1},document:value});}
 function activeHost(){return find(view,doc.selectedId==="square-1"?"soulWorkspaceSquare":"soulArtboard_"+doc.selectedId);}
 function find(item,name){if(!item)return null;if(item.objectName===name)return item;for(const c of item.children||[]){const n=find(c,name);if(n)return n;}return null;}
 function mainGuide(){return find(activeHost(),"soulArtboardTransparencyPreview");}
 function mainPaper(){return find(activeHost(),"soulArtboardPaper");}
}
