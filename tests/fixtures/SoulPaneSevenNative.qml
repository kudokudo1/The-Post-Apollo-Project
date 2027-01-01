import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "widgets"
ShellRoot{
 id:h
 property int step:0
 property int ticks:0
 property bool waiting:false
 TestEvent{id:pointer}
 SoulLayoutDraft{id:d}
 SoulArtboardDraft{id:a;documentWidth:2000;documentHeight:2000}
 PanelWindow{
  screen:Quickshell.screens[0];anchors{top:true;left:true}
  implicitWidth:800;implicitHeight:620;color:"#14101f"
  SoulPaneStack{id:s;x:0;y:0;width:48;height:580;railId:"left-inner";draft:d;horizontal:false;navigatorViewport:v}
  SoulArtboardViewport{id:v;x:100;width:500;height:500;doc:a;drawingTools:d}
  SoulStrokeFaderBand{id:f;x:54;width:40;height:580;draft:d;viewport:v}
 }
 function find(item,name){if(!item)return null;if(item.objectName===name)return item;for(const c of item.children||[]){const p=find(c,name);if(p)return p;}return null;}
 function require(ok,why){if(!ok){console.error("SOUL_PANE7_FAIL",why);waiting=true;Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(i){return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function preset(value){const pane=find(s,"soulPane7BrushSizes"),view=find(pane,"soulPane7BrushViewport"),button=find(pane,"soulBrushSizePreset_"+String(value).replace(".","_"));if(view&&button)view.reveal(button);return button;}
 function aligned(pane,view,bar){
     const n=pane.gridPlan.columns,values=d.brushSizePresets;view.contentY=0;
     for(let i=0;i<n;i++){
         const a=find(pane,"soulBrushSizePreset_"+String(values[i]).replace(".","_"));
         const b=find(pane,"soulBrushSizePreset_"+String(values[i+n]).replace(".","_"));
         if(!a||!b||a.width<22||Math.abs(a.width-b.width)>.1)return false;
         const pa=a.mapToItem(pane,0,0),pb=b.mapToItem(pane,0,0);
         if(Math.abs(pa.x-pb.x)>.1||Math.abs(pb.y-pa.y-22)>.1||pa.x+a.width>bar.mapToItem(pane,0,0).x+.1)return false;
     }
     const star=find(pane,"soulPane7Heading");
     const railOrigin=bar.mapToItem(pane,0,0);
     return star&&star.width<=12&&view.x===star.width+2&&star.mapToItem(pane,0,0).x===0
         &&Math.abs(railOrigin.y)<.1&&Math.abs(bar.height-pane.height)<.1
         &&Math.abs(railOrigin.x+bar.width+1-pane.width)<.1;
 }
 function railEnds(view,bar){
     const selected=d.activeStroke.thickness;
     if(!pointer.mouseClick(bar,bar.width/2,bar.height-2,Qt.LeftButton,Qt.NoModifier,0)
        ||Math.abs(view.contentY-(view.contentHeight-view.height))>.5)return false;
     if(!pointer.mouseClick(bar,bar.width/2,1,Qt.LeftButton,Qt.NoModifier,0)
        ||Math.abs(view.contentY)>.5)return false;
     return d.activeStroke.thickness===selected;
 }
 Timer{interval:220;running:true;repeat:true;onTriggered:{
  if(h.waiting)return;if(++h.ticks>150){h.require(false,"timeout "+h.step);return;}
  const pane=h.find(s,"soulPane7BrushSizes"),view=h.find(pane,"soulPane7BrushViewport"),bar=h.find(pane,"soulPane7BrushScrollbar");
  if(!pane||!view||!bar)return;
  if(h.step===0){
      if(!h.require(JSON.stringify(d.visiblePanes("left-inner"))==="[2,3,7,8,4]"&&h.find(s,"soulNumberedPane_7").height>50&&view.contentHeight>view.height&&bar.visible&&aligned(pane,view,bar)&&h.railEnds(view,bar),"default real placement, aligned compact grid and full-height scrollbar"))return;
      if(!h.require(JSON.stringify(d.brushSizePresets)==="[1,1.5,2,2.5,3,4,5,7,10,12,15,20,25,30,40,50,60,70,80,90,100,150,200,300,400,500,600,700,1000]","exact preset inventory"))return;
      d.togglePaneButton(1,1);a.boards={"square-1":{id:"square-1",x:500,y:500,width:300,height:300,metadata:{paperColor:null},skySeed:1,guideOpacity:40}};v.centerSelected();h.step++;return;
  }
  if(h.step===1){const button=h.preset(12);if(!h.require(button.admitted&&h.click(button)&&d.activeStroke.thickness===12&&button.selected&&h.find(f,"soulStrokeFader_thickness").currentValue===12,"real preset pointer drives actual active tool and fader"))return;h.step++;return;}
  if(h.step===2){const q=v.screenAt(650,650);if(!h.require(q.x>=0&&q.x<v.width&&q.y>=0&&q.y<v.height,"actual board logical point"))return;
      pointer.mousePress(v,q.x,q.y,Qt.LeftButton,Qt.NoModifier,0);pointer.mouseMove(v,q.x+20,q.y,10,Qt.LeftButton,Qt.NoModifier);pointer.mouseRelease(v,q.x+20,q.y,Qt.LeftButton,Qt.NoModifier,0);
      h.step++;return;}
  if(h.step===3){const marks=a.selectedLayer(a.selectedBoard).content,mark=marks[marks.length-1];if(!h.require(mark?.tool==="pencil"&&mark.width===12,"actual committed pencil width from preset"))return;
      d.togglePaneButton(1,0);if(!h.require(d.activeStroke.thickness===10&&h.click(h.preset(25))&&d.activeStroke.thickness===25,"independent Pen size"))return;
      d.togglePaneButton(1,1);if(!h.require(d.activeStroke.thickness===12&&h.preset(12).selected,"Pencil preserved"))return;h.step++;return;}
  if(h.step===4){d.togglePixelBrush();const one=h.preset(1),fraction=h.preset(1.5),huge=h.preset(1000),three=h.preset(3);
      if(!h.require(one.admitted&&!fraction.admitted&&!huge.admitted&&fraction.opacity<1&&huge.opacity<1&&h.click(three)&&d.activeStroke.thickness===3,"Pixel Brush exact 1-3, unsupported sizes visibly faded"))return;
      h.preset(1);const prior=view.contentY;pointer.mouseWheel(view,view.width/2,view.height/2,Qt.NoButton,Qt.NoModifier,0,-120,0);h.step++;return;}
  if(h.step===5){if(!h.require(view.contentY>0,"actual native scroll wheel"))return;h.preset(1000);if(!h.require(view.contentY>0&&h.preset(1000).mapToItem(view,0,0).y>=0,"last preset reachable"))return;
      s.width=180;d.togglePaneButton(1,1);h.step++;return;}
  if(h.step===6){if(!h.require(pane.plan.columns>=3&&pane.width>100&&aligned(pane,view,bar)&&h.railEnds(view,bar),"wide pane same first and later row columns and full-height rail"))return;
      h.waiting=true;pane.grabToImage(img=>{img.saveToFile((Quickshell.env("PA_MANIFEST_OUT")||Quickshell.env("PA_INPUT_OUT"))+"/soul-pane7-brush.png");h.waiting=false;h.step++;});return;}
  if(h.step===7){const old=d.layoutSnapshotText;d.movePane(7,"right-inner",1);d.setPaneExtent(7,125);if(!h.require(d.paneLocation(7)==="right-inner"&&d.fixedPaneExtent(7)===125&&d.layoutSnapshotText!==old,"independent movable/resizable layout owner"))return;
      console.info("SOUL_PANE7_PASS");Qt.quit();}
 }}
}
