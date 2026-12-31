import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "modules"
import "widgets"
ShellRoot{
 id:h
 property int step:0
 property int ticks:0
 property int modeIndex:0
 property bool busy:false
 property var modes:["line","curve","polyline","continuous-curve","bezier","rectangle","ellipse","polygon","star"]
 TestEvent{id:pointer}
 TestCase{id:mouse;when:false}
 PanelWindow{screen:Quickshell.screens[0];anchors{bottom:true;right:true}
    implicitWidth:70;implicitHeight:70;color:"transparent"
    SoulDock{id:dock;menuOpen:window.menuOpen;onToggleRequested:window.toggle()}}
 SoulW{id:window;screen:Quickshell.screens[0]}
 function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children||[]){const q=find(c,n);if(q)return q;}return null;}
 function get(n){return find(window.contentItem,n);}
 function check(ok,label){if(!ok){console.error("SOUL_FIGURE_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(i){return i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function capture(i,n,next){busy=true;i.grabToImage(img=>{if(!check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+n+".png"),"capture "+n))return;busy=false;step=next;});}
 function draw(view,board,index){const x=20+(index%3)*100,y=20+Math.floor(index/3)*100;
    const a=board.mapToItem(view,x,y),b=board.mapToItem(view,x+35,y+15),c=board.mapToItem(view,x+25,y+55),d=board.mapToItem(view,x+70,y+70);
    mouse.mousePress(view,a.x,a.y,Qt.LeftButton,Qt.NoModifier,0);for(const p of [b,c,d])mouse.mouseMove(view,p.x,p.y,20,Qt.LeftButton);mouse.mouseRelease(view,d.x,d.y,Qt.LeftButton,Qt.NoModifier,0);}
 Timer{interval:250;repeat:true;running:true;onTriggered:{
    if(h.busy)return;if(++h.ticks>200){h.check(false,"timeout "+h.step+" mode "+h.modeIndex);return;}
    if(h.step===0){if(dock.buttonItem.alternateArtworkReady&&h.click(dock.buttonItem))h.step++;return;}
    const a=window.artboardDraft,d=window.layoutDraft,archive=window.canvasArchive,view=h.get("soulWorkspaceViewport"),board=h.get("soulWorkspaceSquare");
    if(!view||!board)return;
    if(h.step===1){if(Quickshell.env("SOUL_FIGURE_PHASE")==="read"){if(!archive.busy&&archive.refresh())h.step=20;return;}
      a.resizeSelected(320);a.setGuideOpacity(0);d.setExtent("left-outer",100);d.setExtent("left-inner",180);view.centerSelected();d.colorDraft.selectSlot("secondary");d.colorDraft.editHsv(1/3,1,1);d.colorDraft.selectSlot("primary");d.colorDraft.editHsv(0,1,1);h.step++;return;}
    if(h.step===2){if(!h.check(h.click(h.get("soulPaneOneSection_4_button_2"))&&view.drawingTool==="line"&&d.paneMode(2)===1&&h.get("soulFigureMode"),"actual Figure button and contextual form selector"))return;d.setStroke("3:1","thickness",5);d.setStroke("3:1","opacity",100);h.step++;return;}
    if(h.step===3){if(h.modeIndex>=h.modes.length){h.step=10;return;}const combo=h.get("soulFigureMode");if(!h.check(combo&&h.click(combo)&&combo.popup.visible,"actual form menu "+h.modes[h.modeIndex]))return;h.find(combo.popup.contentItem,"soulFigureModeOptions").positionViewAtIndex(h.modeIndex,0);h.step=4;return;}
    if(h.step===4){const combo=h.get("soulFigureMode"),option=h.find(combo.popup.contentItem,"soulFigureModeOptions")?.itemAtIndex(h.modeIndex);if(!h.check(option&&h.click(option)&&d.figureMode===h.modes[h.modeIndex],"actual selected form "+h.modes[h.modeIndex]))return;h.step=5;return;}
    if(h.step===5){if(h.modeIndex===7){if(d.paneMode(2)!==2){if(!h.check(h.click(h.get("soulPane2Mode_2")),"open actual Sliders mode"))return;return;}const slider=h.get("soulFigureSides"),before=d.figureSides;if(!h.check(slider?.visible&&slider.selectorProfile==="step"&&slider.horizontalLayout&&!slider.slimHorizontalMetalTrack&&slider.horizontalHandlePaintWidthScale===.45&&h.find(slider,"selectorHorizontalThumb")?.width>=8,"same Apollo slider thinner painted grip, unchanged hit geometry"))return;mouse.mouseClick(slider,slider.width-4,slider.height/2,Qt.LeftButton,Qt.NoModifier,0);if(!h.check(d.figureSides>before,"Apollo slider edits Figure parameter"))return;d.figureSides=before;if(!h.check(h.click(h.get("soulPane2Mode_1")),"return actual Tool Group"))return;}if(h.modeIndex===5){const fill=h.get("soulFigureFill");if(!h.check(fill?.visible&&h.click(fill)&&d.figureFill,"actual closed shape fill toggle"))return;}
      h.draw(view,board,h.modeIndex);h.step=6;return;}
    if(h.step===6){const marks=a.selectedLayer(a.selectedBoard).content,m=marks[marks.length-1];if(!h.check(marks.length===h.modeIndex+1&&(h.modeIndex===0?m.tool==="line":m.tool==="figure"&&m.figure.mode===h.modes[h.modeIndex])&&(["polyline","continuous-curve"].includes(h.modes[h.modeIndex])?m.points.length>=3:m.points.length===2),"actual typed geometry "+h.modes[h.modeIndex]))return;h.modeIndex++;h.step=3;return;}
    if(h.step===10){const ink=h.get("soulArtboardStrokePaint_layer-1");if(!ink)return;h.capture(ink,"soul-figure-artwork",11);return;}
    if(h.step===11){if(!h.check(archive.saveSelected(false),"explicit durable figure save"))return;h.step++;return;}
    if(h.step===12){if(archive.busy)return;if(!h.check(a.selectedBoard.archiveRef,"saved figures"))return;h.capture(h.get("soulWidgetFrame"),"soul-figure-tool-group",13);return;}
    if(h.step===13){console.warn("SOUL_FIGURE_WRITE_PASS");Qt.quit();}
    if(h.step===20){if(archive.busy)return;if(!h.check(archive.entries.length===1&&archive.open(archive.entries[0].ref),"cold open"))return;h.step++;return;}
    if(h.step===21){if(archive.busy)return;const marks=a.selectedLayer(a.selectedBoard).content;if(!h.check(marks.length===9&&marks.every((m,i)=>i===0?m.tool==="line":m.figure.mode===h.modes[i]),"exact cold figure types"))return;view.centerSelected();h.step++;return;}
    if(h.step===22){const ink=h.get("soulArtboardStrokePaint_layer-1");if(!ink)return;h.capture(ink,"soul-figure-reopened",23);return;}
    if(h.step===23){console.warn("SOUL_FIGURE_READ_PASS");Qt.quit();}
 }}
}
