import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "modules"
import "widgets"
ShellRoot{
 id:h
 property int step:0
 property int tries:0
 property bool busy:false
 property bool inTick:false
 property string boardIdentity:""
 property string guideStrokeIdentity:""
 property point origin:Qt.point(0,0)
 TestEvent{id:pointer}
 TestCase{id:mouse;when:false}
 PanelWindow{screen:Quickshell.screens[0];anchors{bottom:true;right:true}
  implicitWidth:70;implicitHeight:70;color:"transparent"
  SoulDock{id:dock;menuOpen:window.menuOpen;onToggleRequested:window.toggle()}}
 SoulW{id:window;screen:Quickshell.screens[0]}
 function find(i,name){if(!i)return null;if(i.objectName===name)return i;for(const c of i.children||[]){const p=find(c,name);if(p)return p;}return null;}
 function get(name){return find(window.contentItem,name);}
 function check(ok,label){if(!ok){console.error("SOUL_DRAW_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(i){return i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function grab(item,name){h.busy=true;item.grabToImage(img=>{img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png");h.busy=false;h.step++;});}
 function draw(view,board,x,y,xx,yy){const p=board.mapToItem(view,x,y),q=board.mapToItem(view,xx,yy);mouse.mousePress(view,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);mouse.mouseMove(view,(p.x+q.x)/2,(p.y+q.y)/2,20,Qt.LeftButton);mouse.mouseMove(view,q.x,q.y,20,Qt.LeftButton);mouse.mouseRelease(view,q.x,q.y,Qt.LeftButton,Qt.NoModifier,0);}
 Timer{interval:300;repeat:true;running:true;onTriggered:{
   if(h.busy||h.inTick)return;h.inTick=true;try{if(++h.tries>150){h.check(false,"timeout "+h.step);return;}
   if(h.step===0){if(dock.buttonItem.alternateArtworkReady&&h.click(dock.buttonItem))h.step++;return;}
   const a=window.artboardDraft,d=window.layoutDraft,archive=window.canvasArchive,view=h.get("soulWorkspaceViewport");
   if(!view)return;
   if(h.step===1){
      if(Quickshell.env("SOUL_DRAW_PHASE")==="read"){if(!archive.busy&&archive.refresh())h.step=20;return;}
      a.resizeSelected(320);a.setGuideOpacity(0);d.setExtent("left-outer",100);d.setExtent("left-inner",160);d.setExtent("right-inner",180);view.centerSelected();h.step=80;return;
   }
   if(h.step===80){const c=d.colorDraft,secondary=h.get("soulPaneOneSquareButton_2");if(!h.check(secondary&&pointer.mouseClick(secondary,secondary.width-2,secondary.height/2,Qt.LeftButton,Qt.NoModifier,0)&&c.activeSlot==="secondary"&&c.frontSlot==="secondary","native secondary chip rises independently"))return;c.editHsv(1/3,1,1);h.step=81;return;}
   if(h.step===81){const c=d.colorDraft,p=h.get("soulPaneThreeSquareButton_1");if(!h.check(p&&Qt.colorEqual(h.get("soulPaneThreeSquareButton_2").sample,h.get("soulPaneOneSquareButton_2").sample)&&pointer.mouseClick(p,2,p.height/2,Qt.LeftButton,Qt.NoModifier,0)&&c.activeSlot==="primary"&&c.selectedHex==="#FFFFFF","duplicated Pane3 actual primary selection restores exact value"))return;c.editHsv(0,1,1);h.step=82;return;}
   if(h.step===82){const c=d.colorDraft,secondary=h.get("soulPaneThreeSquareButton_2");if(!h.check(pointer.mouseClick(secondary,secondary.width-2,secondary.height/2,Qt.LeftButton,Qt.NoModifier,0)&&c.selectedHex==="#00FF00"&&c.frontSlot==="secondary","secondary exact retained pick from duplicated swatch"))return;const clear=h.get("soulPaneOneTransparentInk"),p=h.get("soulPaneOneSquareButton_1");if(!h.check(clear.width>p.width&&clear.height<p.height&&clear.y>p.y&&h.click(clear)&&c.selectedAlpha===0&&h.get("soulPaneThreeTransparentInk").selected,"short full-width transparent bar shares zero alpha"))return;h.step=83;return;}
   if(h.step===83){if(!h.check(h.click(h.get("soulPaneOneSection_2_button_1"))&&view.drawingTool==="pen","transparent selected while pen remains usable"))return;const board=h.get("soulWorkspaceSquare"),v=board.mapToItem(view,80,80);mouse.mouseClick(view,v.x,v.y,Qt.LeftButton,Qt.NoModifier,0);h.step=84;return;}
   if(h.step===84){const c=d.colorDraft,p=h.get("soulPaneOneSquareButton_1");if(!h.check(a.selectedLayer(a.selectedBoard).content.length===0&&view.drawingTool==="pen","transparent pen does not invent mark"))return;if(!h.check(pointer.mouseClick(p,2,p.height/2,Qt.LeftButton,Qt.NoModifier,0)&&c.selectedHex==="#FF0000"&&c.selectedAlpha===255&&view.drawingTool==="pen","primary exact retained pick after transparent without closing tool"))return;h.click(h.get("soulPaneOneSection_2_button_1"));h.step=50;return;}
   if(h.step===50){h.grab(h.get("soulPaneOneContents"),"soul-drawing-tool-icons-idle");return;}
   if(h.step===51){h.grab(h.get("soulWidgetFrame"),"soul-ink-pair");return;}
   if(h.step===52){h.step=2;return;}
   if(h.step===2){const top=h.get("soulPaneOneButton");if(!h.check(top&&h.click(top)&&!view.brushActive,"top is unassigned"))return;const brush=h.get("soulPaneOneSection_2_button_2");if(!h.check(brush&&h.click(brush)&&view.brushActive,"native brush selection activates only this tool "+d.paneOneActiveButton+" "+view.drawingTool))return;d.colorDraft.editHsv(0,1,1);d.setStroke("1:1","thickness",12);d.setStroke("1:1","opacity",80);h.origin=Qt.point(a.selectedBoard.x,a.selectedBoard.y);h.step++;return;}
   if(h.step===3){const board=h.get("soulWorkspaceSquare");h.draw(view,board,40,60,140,90);h.step++;return;}
   if(h.step===4){const marks=a.selectedLayer(a.selectedBoard).content;if(!h.check(marks.length===1&&marks[0].kind==="stroke"&&marks[0].tool==="pencil"&&marks[0].color.toLowerCase()==="#ff0000"&&marks[0].width===12&&marks[0].opacity===80&&marks[0].points.length>=2&&a.selectedBoard.x===h.origin.x&&a.selectedBoard.y===h.origin.y,"actual pointer produces one colored logical vector stroke without moving canvas"))return;
      const ink=h.get("soulArtboardStrokePaint_layer-1");if(!ink)return;h.grab(ink,"soul-drawing-red");return;}
   if(h.step===5){
      const ink=h.get("soulNavigatorStrokePaint_layer-1");if(!ink)return;
      h.guideStrokeIdentity=JSON.stringify(a.layerList(a.selectedBoard));
      h.step=184;h.grab(ink,"soul-drawing-nav-before");return;}
   if(h.step===185){if(!h.check(a.setGuideOpacity(65),"change guide coverage independently of marks"))return;h.step++;return;}
   if(h.step===186){
      const main=h.get("soulArtboardTransparencyPreview"),mini=h.get("soulNavigatorGuide"),ink=h.get("soulArtboardStrokePaint_layer-1");
      if(!ink||!main||!mini)return;
      if(!h.check(main.guideCoverage===65&&mini.guideCoverage===65&&JSON.stringify(a.layerList(a.selectedBoard))===h.guideStrokeIdentity,"actual shared guide and selected stroke preserved"))return;
      h.grab(ink,"soul-drawing-red-guide65");return;}
   if(h.step===187){const ink=h.get("soulNavigatorStrokePaint_layer-1");if(!ink)return;h.grab(ink,"soul-drawing-nav-after");return;}
   if(h.step===188){if(!h.check(a.undoStroke()&&a.selectedLayer(a.selectedBoard).content.length===0&&a.redoStroke()&&a.selectedLayer(a.selectedBoard).content.length===1,"single gesture undo and redo"))return;const eraser=h.get("soulPaneOneSection_2_button_4");if(!h.check(h.click(eraser)&&view.drawingTool==="eraser","eraser exclusive"))return;d.setStroke("1:3","thickness",24);d.setStroke("1:3","opacity",100);h.step=30;return;}
   if(h.step===30){const board=h.get("soulWorkspaceSquare");h.draw(view,board,80,50,100,100);h.step=31;return;}
   if(h.step===31){if(!h.check(a.selectedLayer(a.selectedBoard).content[1]?.tool==="eraser","eraser actual mark"))return;h.grab(h.get("soulArtboardStrokePaint_layer-1"),"soul-drawing-erased");return;}
   if(h.step===32){if(!h.check(a.undoStroke()&&a.redoStroke(),"eraser undo redo"))return;if(!h.check(a.addLayer(),"actual second independently selected layer"))return;h.step=320;return;}
   if(h.step===320){const pen=h.get("soulPaneOneSection_2_button_1");if(!h.check(pen?.visible&&h.click(pen),"actual Pen pointer"))return;h.step=321;return;}
   if(h.step===321){if(!h.check(view.drawingTool==="pen","actual pen"))return;d.colorDraft.editHsv(1/3,1,1);d.setStroke("1:0","thickness",20);d.setStroke("1:0","opacity",100);h.step=6;return;}
   if(h.step===6){const board=h.get("soulWorkspaceSquare");h.draw(view,board,60,150,180,170);h.step++;return;}
   if(h.step===7){const layers=a.layerList(a.selectedBoard);if(!h.check(layers.length===2&&layers[0].content.length===2&&layers[1].content.length===1&&layers[1].content[0].color.toLowerCase()==="#00ff00"&&layers[1].content[0].width===20&&layers[1].content[0].tool==="pen","second gesture belongs to independently selected layer"))return;const ink=h.get("soulArtboardStrokePaint_layer-2");if(!ink)return;h.grab(ink,"soul-drawing-green");return;}
   if(h.step===8){const brush=h.get("soulPaneOneSection_2_button_3");if(!h.check(h.click(brush)&&view.drawingTool==="brush","actual brush"))return;d.setStroke("1:2","thickness",100);d.setStroke("1:2","opacity",37);h.step=40;return;}
   if(h.step===40){const pencil=h.get("soulPaneOneSection_2_button_2");if(!h.check(pencil?.label==="✎"&&pencil.showLabel&&pencil.labelPixelSize>=12&&pencil.labelItem.visible,"exact original native Post Apollo Pencil glyph"))return;const pen=h.get("soulPaneOneSection_2_button_1");if(!h.check(pen?.label==="✒"&&pen.showLabel,"canonical Pen nib glyph"))return;for(const tool of ["brush","eraser","spray paint","effects","lasso","wand","bucket","gradient","figure","text","text bubble","protractor","angle selector","hand","eyedropper"]){const ic=h.get("soulDrawingToolIcon_"+tool);if(!h.check(ic&&ic.visible&&ic.width>0&&ic.height>0,"actual left-facing vector icon "+tool))return;}const t=h.get("soulStrokeFader_thickness"),o=h.get("soulStrokeFader_opacity");if(!h.check(t.currentValue===100&&o.currentValue===37&&h.click(h.get("soulPaneOneSection_2_button_1")),"brush values visibly reach faders, switch pen"))return;h.step=41;return;}
   if(h.step===41){const t=h.get("soulStrokeFader_thickness"),o=h.get("soulStrokeFader_opacity");if(!h.check(view.drawingTool==="pen"&&t.currentValue===20&&o.currentValue===100&&h.click(h.get("soulPaneOneSection_2_button_2")),"Pen exact retained settings"))return;h.step=42;return;}
   if(h.step===42){const t=h.get("soulStrokeFader_thickness"),o=h.get("soulStrokeFader_opacity");if(!h.check(view.drawingTool==="pencil"&&t.currentValue===12&&o.currentValue===80&&h.click(h.get("soulPaneOneSection_2_button_4")),"Pencil exact retained settings"))return;h.step=43;return;}
   if(h.step===43){const t=h.get("soulStrokeFader_thickness"),o=h.get("soulStrokeFader_opacity");if(!h.check(view.drawingTool==="eraser"&&t.currentValue===24&&o.currentValue===100&&h.click(h.get("soulPaneOneSection_2_button_3")),"Eraser exact retained settings"))return;h.step=44;return;}
   if(h.step===44){const t=h.get("soulStrokeFader_thickness"),o=h.get("soulStrokeFader_opacity");if(!h.check(view.drawingTool==="brush"&&t.currentValue===100&&o.currentValue===37,"Brush exact retained settings on return"))return;d.setStroke("1:2","thickness",20);d.setStroke("1:2","opacity",100);h.grab(h.get("soulPaneOneContents"),"soul-drawing-tool-icons");return;}
   if(h.step===45){const board=h.get("soulWorkspaceSquare"),p=board.mapToItem(view,210,200);mouse.mouseClick(view,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);h.step=9;return;}
   if(h.step===9){const marks=a.selectedLayer(a.selectedBoard).content;if(!h.check(marks.length===2&&marks[1].points.length===1&&marks[1].tool==="brush","single click produces one dot"))return;h.grab(h.get("soulArtboardStrokePaint_layer-2"),"soul-drawing-brush");return;}
   if(h.step===10){a.addLayer();if(!h.check(h.click(h.get("soulPaneOneSection_2_button_5"))&&view.drawingTool==="spray","real Spray tool slot 5"))return;d.colorDraft.editHsv(2/3,1,1);d.setStroke("1:4","thickness",36);d.setStroke("1:4","opacity",70);h.step=46;return;}
   if(h.step===46){const board=h.get("soulWorkspaceSquare");h.draw(view,board,50,240,155,260);h.step=47;return;}
   if(h.step===47){const marks=a.selectedLayer(a.selectedBoard).content;if(!h.check(marks.length===1&&marks[0].tool==="spray"&&marks[0].width===36&&marks[0].opacity===70&&a.undoStroke()&&a.redoStroke(),"actual spray mark and undo redo"))return;h.step=60;return;}
   if(h.step===60){const ink=h.get("soulArtboardStrokePaint_layer-3");if(!ink)return;h.grab(ink,"soul-drawing-spray");return;}
   if(h.step===61){h.step=48;return;}
   if(h.step===48){if(!h.check(h.click(h.get("soulPaneOneSection_2_button_6"))&&view.drawingTool==="stamp"&&view.brushActive,"actual Effects stamp tool"))return;const board=h.get("soulWorkspaceSquare");h.draw(view,board,80,80,110,110);h.step=49;return;}
   if(h.step===49){if(!h.check(a.selectedLayer(a.selectedBoard).content.length===2&&a.selectedLayer(a.selectedBoard).content[1].tool==="stamp"&&a.undoStroke()&&a.selectedLayer(a.selectedBoard).content.length===1&&a.selectedBoard.x===h.origin.x&&a.selectedBoard.y===h.origin.y&&h.click(h.get("soulPaneOneSection_4_button_2"))&&d.figureMode==="line"&&view.drawingTool==="line","actual Effects stamp and undo; choose Figure default Straight Line"))return;a.addLayer();d.colorDraft.editHsv(.16,1,1);d.setStroke("3:1","thickness",7);d.setStroke("3:1","opacity",100);h.step=70;return;}
   if(h.step===70){const board=h.get("soulWorkspaceSquare");h.draw(view,board,40,110,150,130);h.step=71;return;}
   if(h.step===71){const mark=a.selectedLayer(a.selectedBoard).content[0];if(!h.check(mark?.tool==="line"&&mark.points.length===2&&mark.width===7,"actual line has exactly two immutable endpoints"))return;h.grab(h.get("soulArtboardStrokePaint_layer-4"),"soul-drawing-line");return;}
   if(h.step===72){if(!h.check(h.click(h.get("soulPaneOneSection_4_button_7"))&&view.handActive&&!view.brushActive,"Hand actual selected pan mode"))return;h.origin=Qt.point(a.selectedBoard.x,a.selectedBoard.y);h.step=73;return;}
   if(h.step===73){const board=h.get("soulWorkspaceSquare");h.boardIdentity=String(a.cameraX);h.draw(view,board,120,120,40,120);h.step=74;return;}
   if(h.step===74){if(!h.check(a.selectedBoard.x===h.origin.x&&a.selectedBoard.y===h.origin.y&&Math.abs(a.cameraX-Number(h.boardIdentity))>10&&h.click(h.get("soulPaneOneSection_4_button_1"))&&view.selectActive&&!view.handActive,"Hand pans over canvas without moving artboard, choose actual Select"))return;view.centerSelected();h.step=75;return;}
   if(h.step===75){const original=h.get("soulWorkspaceSquare"),p=original.mapToItem(view,120,160);if(!h.check(a.selectedLayer(a.selectedBoard).id==="layer-4","other actual layer selected"))return;mouse.mouseClick(view,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);h.step=76;return;}
   if(h.step===76){if(view.hitJob||view.sampleBinding)return;if(!h.check(a.selectedLayer(a.selectedBoard).id==="layer-2"&&a.selectedBoard.x===h.origin.x&&a.selectedBoard.y===h.origin.y&&h.click(h.get("soulPaneOneSection_4_button_8"))&&view.eyedropperActive&&!view.selectActive,"Select actual vector layer, choose Eyedropper"))return;const board=h.get("soulWorkspaceSquare"),q=board.mapToItem(view,120,160);mouse.mouseClick(view,q.x,q.y,Qt.LeftButton,Qt.NoModifier,0);h.step=77;return;}
   if(h.step===77){if(view.sampleBinding)return;if(!h.check(d.colorDraft.selectedHex==="#00FF00"&&d.colorDraft.selectedAlpha===255,"Eyedropper actual composed green from art pixels, not guide"))return;const board=h.get("soulWorkspaceSquare"),q=board.mapToItem(view,300,300);mouse.mouseClick(view,q.x,q.y,Qt.LeftButton,Qt.NoModifier,0);h.step=78;return;}
   if(h.step===78){if(view.sampleBinding)return;if(!h.check(d.colorDraft.selectedAlpha===0&&h.click(h.get("soulPaneOneSection_3_button_1"))&&view.lassoActive,"Eyedropper transparent pixel, choose Lasso"))return;a.addLayer();h.step=90;return;}
   if(h.step===90){const board=h.get("soulWorkspaceSquare"),p=board.mapToItem(view,20,20),q=board.mapToItem(view,80,20),r=board.mapToItem(view,80,80),z=board.mapToItem(view,20,80);mouse.mousePress(view,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);for(const t of [q,r,z,p])mouse.mouseMove(view,t.x,t.y,20,Qt.LeftButton);mouse.mouseRelease(view,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);h.step=91;return;}
   if(h.step===91){if(!h.check(a.activeRegion?.pixels>=3000&&a.activeRegion.pixels<=3800&&a.selectedLayer(a.selectedBoard).content.length===0,"actual pointer Lasso selects mask, no artwork mutation"))return;d.colorDraft.selectSlot("secondary");d.colorDraft.editHsv(2/3,1,1);d.colorDraft.selectSlot("primary");d.colorDraft.editHsv(0,1,1);if(!h.check(h.click(h.get("soulPaneOneSection_3_button_4"))&&view.gradientActive&&h.get("soulToolGroupPane"),"actual Gradient and contextual Tool Group"))return;d.setStroke("2:3","opacity",100);h.step=92;return;}
   if(h.step===92){const board=h.get("soulWorkspaceSquare");h.draw(view,board,20,50,80,50);h.step=93;return;}
   if(h.step===93){const mark=a.selectedLayer(a.selectedBoard).content[0];if(!h.check(mark?.kind==="region-fill"&&mark.paint.kind==="gradient"&&mark.paint.colorA.hex==="#FF0000"&&mark.paint.colorB.hex==="#0000FF","actual selected-mask two-color Gradient"))return;h.grab(h.get("soulArtboardStrokePaint_layer-5"),"soul-drawing-gradient");return;}
   if(h.step===94){a.clearRegion();if(!h.check(h.click(h.get("soulPaneOneSection_3_button_2"))&&view.wandActive&&h.get("soulRegionContiguous")?.visible&&!h.get("soulWandTolerance")?.visible,"actual Wand Tool Group, tolerance separate"))return;a.wandTolerance=16;const board=h.get("soulWorkspaceSquare"),q=board.mapToItem(view,25,50);mouse.mouseClick(view,q.x,q.y,Qt.LeftButton,Qt.NoModifier,0);h.step=95;return;}
   if(h.step===95){if(view.sampleBinding)return;if(!h.check(a.activeRegion?.pixels>0&&a.activeRegion.pixels<3600,"actual contiguous Wand chooses bounded color matches"))return;h.origin=Qt.point(a.activeRegion.pixels,0);h.guideStrokeIdentity=JSON.stringify(a.layerList(a.selectedBoard));h.step=105;h.grab(h.get("soulWidgetFrame"),"soul-wand-tool-group");return;}
   if(h.step===106){if(d.paneMode(2)!==2){if(!h.check(h.click(h.get("soulPane2Mode_2")),"open actual Sliders mode"))return;return;}const slider=h.get("soulWandTolerance"),track=h.find(slider,"selectorHorizontalTrack");if(!h.check(track&&track.visible&&pointer.mouseClick(track,track.width-1,track.height/2,Qt.LeftButton,Qt.NoModifier,0),"actual Wand tolerance pointer inside track endpoint"))return;h.step=96;return;}
   if(h.step===96){if(!h.check(a.wandTolerance===255&&a.activeRegion?.pixels===102400&&a.activeRegion.pixels>h.origin.x&&JSON.stringify(a.layerList(a.selectedBoard))===h.guideStrokeIdentity,"real tolerance recomputes same sample without painting"))return;if(!h.check(h.click(h.get("soulPane2Mode_1")),"return actual Tool Group"))return;a.wandTolerance=16;a.regionContiguous=false;a.regionOperation="replace";h.step=97;return;}
   if(h.step===97){if(!h.check(a.activeRegion?.pixels>0&&a.activeRegion.pixels<3600,"global match real distinct options"))return;a.clearRegion();a.wandTolerance=0;a.regionContiguous=true;if(!h.check(h.click(h.get("soulPaneOneSection_3_button_1"))&&view.lassoActive,"return Lasso for bucket region"))return;const board=h.get("soulWorkspaceSquare"),p=board.mapToItem(view,200,20),q=board.mapToItem(view,240,20),r=board.mapToItem(view,240,60),z=board.mapToItem(view,200,60);mouse.mousePress(view,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);for(const t of [q,r,z,p])mouse.mouseMove(view,t.x,t.y,20,Qt.LeftButton);mouse.mouseRelease(view,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);h.step=98;return;}
   if(h.step===98){if(!h.check(a.activeRegion?.pixels>1000&&h.click(h.get("soulPaneOneSection_3_button_3"))&&view.bucketActive,"actual mask for Bucket"))return;d.colorDraft.editHsv(1/3,1,1);d.setStroke("2:2","opacity",100);const board=h.get("soulWorkspaceSquare"),q=board.mapToItem(view,220,40);mouse.mouseClick(view,q.x,q.y,Qt.LeftButton,Qt.NoModifier,0);h.step=99;return;}
   if(h.step===99){const marks=a.selectedLayer(a.selectedBoard).content;if(!h.check(marks.length===2&&marks[1].paint.kind==="solid"&&marks[1].paint.color==="#00ff00"&&a.undoStroke()&&a.redoStroke(),"Bucket committed actual mask fill and undo redo"))return;a.clearRegion();h.step=100;return;}
   if(h.step===100){const ink=h.get("soulArtboardStrokePaint_layer-5");if(!ink)return;h.grab(ink,"soul-drawing-region-filled");return;}
   if(h.step===101){const l=a.selectedLayer(a.selectedBoard);if(!h.check(h.click(h.get("soulPaneOneSection_3_button_3"))&&!view.bucketActive&&a.createLayerTag("Ink sample","#123456")&&a.setLayerLocked(l.id,true)&&!a.beginStroke(10,10,"#ff0000",10,100)&&!a.commitRegion(l.content[0].runs,l.content[0].paint)&&!a.setLayerOpacity(l.id,25)&&!a.undoStroke()&&a.setLayerLocked(l.id,false)&&a.undoStroke()&&a.redoStroke()&&a.setLayerLocked(l.id,true)&&archive.saveSelected(false),"locked actual writes and history refused, unlock restores, exact tag saved"))return;h.step=11;return;}
   if(h.step===11){if(archive.busy)return;if(!h.check(a.selectedBoard.archiveRef&&archive.entries.length===1,"saved actual vector marks"))return;console.warn("SOUL_DRAW_WRITE_PASS");Qt.quit();}
   if(h.step===20){if(archive.busy)return;if(!h.check(archive.entries.length===1&&archive.open(archive.entries[0].ref),"open actual saved document"))return;h.step++;return;}
   if(h.step===21){if(archive.busy)return;if(!h.check(a.selectedBoard.guideOpacity===65,"cold process guide coverage persists with independent vector marks"))return;const layers=a.layerList(a.selectedBoard);if(!h.check(layers.length===5&&layers[4].locked===true&&layers[4].tagId==="tag-1"&&a.selectedBoard.layerTags[0].hex==="#123456"&&layers[4].content.length===2&&layers[4].content.every(m=>m.kind==="region-fill")&&layers[3].content[0].tool==="line"&&layers[3].content[0].points.length===2&&layers[2].content[0].tool==="spray"&&layers[0].content[0].color.toLowerCase()==="#ff0000"&&layers[0].content[1].tool==="eraser"&&layers[1].content.length===2&&layers[1].content[1].points.length===1,"cold process exact layer marks and dot"))return;view.centerSelected();h.step++;return;}
   if(h.step===22){const ink=h.get("soulArtboardStrokePaint_layer-1");if(!ink)return;h.grab(ink,"soul-drawing-red-reopened");return;}
   if(h.step===23){const ink=h.get("soulArtboardStrokePaint_layer-3");if(!ink)return;h.grab(ink,"soul-drawing-spray-reopened");return;}
   if(h.step===24){const ink=h.get("soulArtboardStrokePaint_layer-5");if(!ink)return;h.grab(ink,"soul-drawing-region-reopened");return;}
   if(h.step===25){console.warn("SOUL_DRAW_READ_PASS");Qt.quit();}
 }finally{h.inTick=false;}
 }}
}
