import QtQuick
import Quickshell
import Quickshell.Wayland
import "widgets"
import "widgets/SoulTransparencyPaint.js" as Guide

ShellRoot {
 id:h
 property int phase:0
 property int ticks:0
 property int modeIndex:0
 property int levelIndex:0
 property bool waiting:false
 property var modes:["random","checker","fixed","live"]
 property var levels:[0,35,65,100]
 property string layerState:""
 property int seed:0
 readonly property string asset:Quickshell.env("SOUL_COVERAGE_ASSET_SHA")
 SoulArtboardDraft{id:doc}
 SoulLayoutDraft{id:layout}
 PanelWindow{
  screen:Quickshell.screens[0];anchors{top:true;left:true}
  implicitWidth:960;implicitHeight:480;color:"#14101f"
  SoulArtboardViewport{id:v;x:0;y:0;width:440;height:400;doc:doc}
  SoulPaneFiveNavigator{id:nav;x:455;y:0;width:180;height:210;viewport:v}
  SoulPaneSixModeOne{id:controls;x:455;y:220;width:245;height:240;draft:layout;viewport:v}
  SoulSkyGuideSettings{id:guideControls;x:705;y:240;width:240;doc:doc}
  Canvas{
    id:verticalTrack;x:720;y:10;width:24;height:210
    readonly property var mode:doc.selectedBoard?.skyGuide??null
    readonly property int seed:doc.selectedBoard?.skySeed??0
    readonly property var stars:v.guideStars
    onModeChanged:requestPaint()
    onSeedChanged:requestPaint()
    onStarsChanged:requestPaint()
    onPaint:Guide.paintTrack(getContext("2d"),width,height,.4,seed,mode,stars,0,0,width,height,6,true)
  }
 }
 function find(item,name){if(!item)return null;if(item.objectName===name)return item;for(const c of item.children||[]){const n=find(c,name);if(n)return n;}return null;}
 function check(ok,why){if(!ok){console.error("SOUL_GUIDE_COVERAGE_FAIL",why);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function capture(item,name,next){if(!check(item&&item.visible,"visible "+name))return;h.waiting=true;item.grabToImage(img=>{if(!h.check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"capture "+name))return;h.waiting=false;h.phase=next;});}
 function boardHost(){return find(v,doc.selectedId==="square-1"?"soulWorkspaceSquare":"soulArtboard_"+doc.selectedId);}
 function artwork(){return find(boardHost(),"soulSceneArtworkComposite_"+doc.selectedId);}
 function mainGuide(){return find(boardHost(),"soulArtboardTransparencyPreview");}
 function layer(){return JSON.stringify(doc.layerList(doc.selectedBoard));}
 Timer{
  interval:200;repeat:true;running:true
  onTriggered:{
   if(++h.ticks>280){h.check(false,"timeout "+h.phase);return;}
   if(h.waiting)return;
   if(h.phase===0){
      if(!h.check(doc.importImage({kind:"image",sha256:h.asset,width:32,height:32},"file://"+Quickshell.env("SOUL_COVERAGE_ASSET"),500,350,"Fixture")&&doc.resizeSelected(300),"real admitted test image and larger canvas"))return;
      v.centerSelected();h.layerState=h.layer();h.seed=doc.selectedBoard.skySeed;h.phase++;return;
   }
   if(h.phase===1){const image=h.artwork();if(!image||!image.visible||!image.rawReady)return;h.capture(image,"unchanged-art-before",2);return;}
   if(h.phase===2){
      const mode=h.modes[h.modeIndex],utc=mode==="live"?new Date().toISOString().slice(0,19):"2026-12-30T00:00:00";
      if(!h.check(doc.setSkyGuide(mode,0,0,utc)&&doc.setGuideOpacity(h.levels[h.levelIndex]),"set real guide mode and explicit coverage"))return;
      h.phase++;return;
   }
   if(h.phase===3){
      const m=h.mainGuide(),n=find(nav,"soulNavigatorGuide"),track=find(controls,"soulPane6OpacityGuideTrack"),level=h.levels[h.levelIndex],mode=h.modes[h.modeIndex];
      if(!m||!n||!track)return;
      if(mode==="live"||mode==="fixed"){
          const reader=find(v,"soulAstroGuideReader");if(!reader||reader.pending||reader.receiptKey!==reader.key||reader.stars.length<100)return;
          if(!h.check(JSON.stringify(reader.stars)===JSON.stringify(n.stars)&&JSON.stringify(reader.stars)===JSON.stringify(track.stars),"same exact actual AstroTerm receipt, no fabricated positions"))return;
      }
      if(!h.check(m.guideCoverage===level&&n.guideCoverage===level&&m.opacity===1&&n.opacity===1&&doc.selectedBoard.skySeed===h.seed&&h.layer()===h.layerState&&controls.guideOpacity===level,"same main and navigator coverage, seed and artwork unchanged"))return;
      h.capture(m,mode+"-main-"+level,4);return;
   }
   if(h.phase===4){h.capture(find(nav,"soulNavigatorGuide"),h.modes[h.modeIndex]+"-nav-"+h.levels[h.levelIndex],5);return;}
   if(h.phase===5){if(h.levelIndex===1){h.capture(find(controls,"soulPane6OpacityGuideTrack"),h.modes[h.modeIndex]+"-track",51);return;}h.phase=6;return;}
   if(h.phase===51){if(h.modes[h.modeIndex]==="checker"){h.capture(verticalTrack,"checker-vertical-track",6);return;}h.phase=6;return;}
   if(h.phase===6){
      h.levelIndex++;
      if(h.levelIndex<h.levels.length){if(!h.check(doc.setGuideOpacity(h.levels[h.levelIndex]),"next coverage"))return;h.phase=3;return;}
      h.modeIndex++;h.levelIndex=0;
      if(h.modeIndex<h.modes.length){h.phase=2;return;}
      h.phase=7;return;
   }
   if(h.phase===7){const img=h.artwork();if(!h.check(h.layer()===h.layerState&&img?.visible&&img.rawReady,"actual preserved visible artwork composite"))return;h.capture(img,"unchanged-art-after",8);return;}
   if(h.phase===8){if(!h.check(doc.spawnCanvas(500,350,180,120,{dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:"#ffffff"},"Paper")&&doc.setGuideOpacity(0),"real paper board independent"))return;v.centerSelected();h.phase++;return;}
   if(h.phase===9){
      const p=find(boardHost(),"soulArtboardPaper"),m=h.mainGuide(),n=find(nav,"soulNavigatorGuide");
      if(!p||!m||!n)return;
      if(!h.check(p.visible&&!m.visible&&!n.visible&&String(p.color)==="#ffffff","paper not affected by sparse guide"))return;h.capture(p,"unchanged-paper",10);return;
   }
   if(h.phase===10){h.modeIndex=0;h.phase=11;return;}
   if(h.phase===11){
      const mode=h.modes[h.modeIndex],utc=mode==="live"?new Date().toISOString().slice(0,19):"2026-12-30T00:00:00";
      const spec=mode==="random"?null:mode==="checker"?{mode:"checker"}:{mode:mode,lat:0,lon:0,utc:utc};
      if(!h.check(doc.spawnCanvas(500,350,300,220,{dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:null},"Default "+mode,spec)&&!("guideOpacity" in doc.selectedBoard),"new transparent board with absent guide coverage"))return;
      v.centerSelected();h.phase++;return;
   }
   if(h.phase===12){
      const mode=h.modes[h.modeIndex],m=h.mainGuide(),n=find(nav,"soulNavigatorGuide"),slider=find(guideControls,"soulSkyGuideDensity"),layerSlider=find(controls,"soulPane6OpacitySlider");
      if(!m||!n||!slider||!layerSlider)return;
      if(mode==="live"||mode==="fixed"){const reader=find(v,"soulAstroGuideReader");if(!reader||reader.pending||reader.receiptKey!==reader.key||reader.stars.length<100)return;}
      if(!h.check(m.guideCoverage===40&&n.guideCoverage===40&&controls.guideOpacity===40&&slider.currentValue===40&&layerSlider.currentValue===100&&m.visible&&n.visible,"canonical patterned New default and actual slider"))return;
      h.capture(m,"default-"+mode+"-main",13);return;
   }
   if(h.phase===13){h.capture(find(nav,"soulNavigatorGuide"),"default-"+h.modes[h.modeIndex]+"-nav",14);return;}
   if(h.phase===14){
      if(!h.check(doc.setGuideOpacity(100)&&doc.selectedBoard.guideOpacity===100&&doc.exportSnapshot(doc.selectedId).guideOpacity===100,"explicit full gray survives document snapshot"))return;
      h.modeIndex++;h.phase=h.modeIndex<h.modes.length?11:15;return;
   }
   if(h.phase===15){console.info("SOUL_GUIDE_COVERAGE_NATIVE_PASS modes=4 levels=4 main=1 navigator=1 track=1 actual_receipts=2 seed=1 art=1 paper=1 new_default=4 explicit100=1");Qt.quit();}
  }
 }
}
