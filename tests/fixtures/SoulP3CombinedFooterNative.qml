import QtQuick
import QtTest
import Quickshell
import "widgets"
import "widgets/SoulPaneThreeControlStrip.js" as Strip
ShellRoot{
 id:h;property int step:0;property int ticks:0;property int sizeIndex:0;property int shapeIndex:0;property bool waiting:false
 property var sizes:[{w:240,h:300},{w:148,h:220},{w:100,h:220},{w:48,h:170}]
 property var shapes:["star","square","triangle","circle"]
 property int shrinkIndex:0;property var shrinkSizes:[{w:240,h:140},{w:240,h:92},{w:148,h:100},{w:100,h:112}]
 property var originalFooter:null;property var originalStrip:null;property point footerAt;property point hexAt;property point hueAt;property real oldValue:0
 TestEvent{id:pointer}
 SoulColorDraft{id:ink}
 SoulArtboardDraft{id:board}
 QtObject{id:guide;property var doc:board;property var guideStars:[]}
 Window{id:w;visible:true;width:640;height:430;color:"#14101f"
   SoulPaneThreeEditor{id:pane;x:12;y:12;width:240;height:300;draft:ink;guideViewport:guide}
 }
 function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const c of i.children||[]){const q=find(c,n);if(q)return q;}return null}
 function get(n){return find(pane,n)}
 function check(ok,msg){if(!ok){console.error("SOUL_PERSPECTIVE3D_FAIL p3 footer",step,sizeIndex,shapeIndex,msg);waiting=true;Qt.exit(1)}return ok}
 function click(b,x,y){return !!b&&b.visible&&pointer.mouseClick(b,x??b.width/2,y??b.height/2,Qt.LeftButton,Qt.NoModifier,0)}
 function same(a,b){return Math.abs(a.x-b.x)<.1&&Math.abs(a.y-b.y)<.1}
 function capture(name,next){waiting=true;pane.grabToImage(img=>{if(!check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"actual capture"))return;waiting=false;step=next})}
 Timer{interval:170;repeat:true;running:true;onTriggered:{
   if(waiting)return;if(++ticks>180){check(false,"timeout");return}
   if(Quickshell.env("SOUL_SNAP_PHASE")==="read"){waiting=true;console.info("SOUL_PERSPECTIVE3D_PASS p3 footer read");Qt.quit();return}
   if(step===0){w.requestActivate();if(!w.active)return;ink.selectHex("#123456");step++;return}
   if(step===1){const s=sizes[sizeIndex];pane.width=s.w;pane.height=s.h;pane.mode=1;shapeIndex=0;step++;return}
   const strip=get("soulPane3ControlStrip"),footer=get("soulPane3InkFooter"),hex=get("soulPane3SelectedHex"),hue=get("soulPane3Slider_h"),rail=get("soulPane3PickerShapeRail")
   if(!strip||!footer||!hex)return;
   if(step===2){
      const wheel=get("soulPane3HsvWheel");
      if(!check(Math.abs(Strip.footerHeight(footer.width,Math.max(pane.height,48),footer.channelCount)-footer.implicitHeight)<.1,"exact measured footer geometry "+[footer.width,footer.implicitHeight,Strip.footerHeight(footer.width,Math.max(pane.height,48),footer.channelCount)]))return;
      if(!check(wheel&&rail?.columns===4&&!hue,"real Wheel owns only the four shape buttons"))return;
      if(!check(wheel.mapToItem(pane,0,wheel.height).y<=strip.mapToItem(pane,0,0).y+.1&&Math.abs(strip.mapToItem(pane,0,strip.height).y-footer.mapToItem(pane,0,0).y)<.1,"same compact bottom control band above pinned readout"))return;
      if(!check(strip.height===24&&get("soulPane3ShapeViewport").width===strip.width&&Math.abs(rail.width-Math.max(strip.width,46))<.15,"full-width shape rail in fixed band"))return;
      originalFooter=footer;originalStrip=strip;footerAt=footer.mapToItem(pane,0,0);hexAt=hex.mapToItem(pane,0,0);hueAt=strip.mapToItem(pane,0,0);
      step++;return;
   }
   if(step===3){const id=shapes[shapeIndex],b=get("soulPane3PickerShape_"+id);if(!check(click(b)&&ink.pickerShape===id&&b.selected,"actual shape pointer "+id))return;
      shapeIndex++;if(shapeIndex===shapes.length)step++;return;}
   if(step===4){oldValue=ink.channelValue("h");capture("p3-wheel-"+sizes[sizeIndex].w,5);return;}
   if(step===5){pane.mode=2;step++;return;}
   if(step===6){const sliders=get("soulPane3SliderWorkspace"),red=get("soulPane3Slider_r");if(!sliders||!red)return;
      if(!check(originalFooter===footer&&originalStrip===strip&&same(footerAt,footer.mapToItem(pane,0,0))&&same(hexAt,hex.mapToItem(pane,0,0))&&same(hueAt,strip.mapToItem(pane,0,0))&&hue?.currentValue===oldValue&&!rail&&hue.width===strip.width&&strip.height===24,"same persistent strip/footer and full-width Slider-only Hue"))return;
      for(const key of ["s","v","r","g","b","h"]){const c=get("soulPane3Slider_"+key);if(!check(c&&find(c,"soulP3StarHandle")&&find(c,"selectorHorizontalThumb").color.a===0,"real star grip in Slider channel "+key))return;}
      if(!check(click(hue,hue.width*(oldValue>179?.22:.78),hue.height/2)&&Math.abs(hue.currentValue-oldValue)>1,"actual full-width Hue pointer in Slider"))return;
      hue.forceActiveFocus();oldValue=hue.currentValue;pointer.keyClick(Qt.Key_Right,Qt.NoModifier,0);
      if(!check(hue.currentValue===Math.min(359,oldValue+1),"actual slider keyboard detent"))return;
      if(sizeIndex===0){
         const thumb=find(red,"selectorHorizontalThumb"),from=thumb.mapToItem(red,thumb.width/2,thumb.height/2),before=red.currentValue,target=red.width*(before>127?.2:.8);
         pointer.mousePress(red,from.x,from.y,Qt.LeftButton,Qt.NoModifier,0);
         pointer.mouseMove(red,target,from.y,20,Qt.LeftButton,Qt.NoModifier);
         if(!check(red.currentValue===before&&red.stepPreviewActive,"actual star drag previews without committing"))return;
         pointer.mouseRelease(red,target,from.y,Qt.LeftButton,Qt.NoModifier,0);
         if(!check(red.currentValue!==before,"actual released star drag updates same color owner"))return;
         waiting=true;find(hue,"soulP3StarHandle").grabToImage(img=>{if(!check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/p3-star-hue.png"),"native Hue four-point solar handle pixels"))return;
         find(red,"soulP3StarHandle").grabToImage(img2=>{if(!check(img2.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/p3-star-red.png"),"native red solar handle pixels"))return;waiting=false;capture("p3-slider-"+sizes[sizeIndex].w,7);});});return;
      }
      capture("p3-slider-"+sizes[sizeIndex].w,7);return;}
   if(step===7){sizeIndex++;if(sizeIndex<sizes.length){step=1;return;}
      pane.width=240;pane.height=300;pane.mode=1;step++;return;}
   if(step===8){const primary=get("soulPaneThreeSquareButton_1"),secondary=get("soulPaneThreeSquareButton_2"),clear=get("soulPaneThreeTransparentInk");
      if(!check(primary&&secondary&&clear&&click(secondary,secondary.width-2,secondary.height-2)&&ink.activeSlot==="secondary","real secondary swatch pointer"))return;
      if(!check(click(clear)&&ink.selectedAlpha===0&&hex.text==="TRANSPARENT","actual transparent button remains"))return;
      if(!check(click(primary,2,2)&&ink.activeSlot==="primary"&&ink.selectedAlpha===255,"real primary restore"))return;
      step=9;return;}
   if(step===9){const s=shrinkSizes[shrinkIndex];pane.mode=1;pane.width=s.w;pane.height=s.h;step=10;return;}
   if(step===10){const wheel=get("soulPane3HsvWheel"),v=get("soulPane3CompactViewport");
      if(!check(!pane.overflow&&wheel&&Math.abs(v.contentY)<.1&&Math.abs(footer.mapToItem(pane,0,footer.height).y-pane.height)<.1&&wheel.mapToItem(pane,0,0).y===0&&wheel.mapToItem(pane,0,wheel.height).y<=strip.mapToItem(pane,0,0).y+.1,"resize reserves real top picker and bottom footer "+[pane.width,pane.height,pane.overflow,footer.height,strip.height]))return;
      if(!check(click(get("soulPane3PickerShape_star"))&&ink.pickerShape==="star","footer control remains hit-testable before minimum"))return;
      pane.mode=2;step=11;return;}
   if(step===11){const v=get("soulPane3CompactViewport"),body=get("soulPane3SliderWorkspace"),bar=get("soulPane3SliderScrollbar");if(!check(!pane.overflow&&body&&!rail&&hue&&Math.abs(footer.mapToItem(pane,0,footer.height).y-pane.height)<.1,"Slider keeps identical pinned bottom through resize"))return;
      if(shrinkIndex===0){if(!check(bar?.visible&&bar.starStyle&&bar.starSceneGraphRenderer&&bar.handleItem&&bar.starSvgPath(10,10).split(" L ").length===10,"actual five-point inner Slider scrollbar"))return;
          const before=body.contentY,selected=ink.selectedHex;
          if(!check(click(bar,bar.width/2,bar.height-1)&&body.contentY>before&&ink.selectedHex===selected,"actual inner star scrollbar travel does not change ink"))return;
          const mark=bar.handleItem.item.children.find(c=>c.visible&&String(c).includes("Shape"));if(!check(!!mark,"actual five-point scene graph mark"))return;
          waiting=true;mark.grabToImage(img=>{if(!check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/p3-scroll-five-star.png"),"actual five-point scrollbar pixels"))return;waiting=false;shrinkIndex++;step=9;});return;}
      shrinkIndex++;if(shrinkIndex<shrinkSizes.length){step=9;return;}pane.mode=1;pane.width=148;pane.height=45;step=12;return;}
   if(step===12){const v=get("soulPane3CompactViewport");if(!check(pane.overflow&&v.contentHeight>v.height,"true fixed band shortage scrolls"))return;const bar=get("soulPane3CompactScrollbar");if(!check(bar&&!bar.starStyle&&click(bar,bar.width/2,bar.height-1),"Wheel retains actual ordinary compact scrollbar endpoint"))return;step=13;return;}
   if(step===13){if(!check(Math.abs(footer.mapToItem(pane,0,footer.height).y-pane.height)<.1,"end of actual overflow reveals complete bottom edge"))return;pane.height=180;step=14;return;}
   if(step===14){const v=get("soulPane3CompactViewport");if(!check(!pane.overflow&&v.contentY===0&&Math.abs(footer.mapToItem(pane,0,footer.height).y-pane.height)<.1,"grow clears stale scroll and restaples footer"))return;pane.mode=2;pane.height=45;step=15;return;}
   if(step===15){const v=get("soulPane3CompactViewport"),bar=get("soulPane3CompactScrollbar");if(!check(pane.overflow&&bar?.visible&&bar.starStyle&&bar.starSceneGraphRenderer&&click(bar,bar.width/2,bar.height-1),"true short Slider overflow five-point outer rail"))return;step=16;return;}
   if(step===16){if(!check(Math.abs(footer.mapToItem(pane,0,footer.height).y-pane.height)<.1,"outer star reaches pinned footer"))return;pane.height=180;step=17;return;}
   if(step===17){const v=get("soulPane3CompactViewport");if(!check(!pane.overflow&&v.contentY===0&&hue&&hue.width===strip.width&&!rail,"Slider restores full-width pinned control band"))return;waiting=true;console.info("SOUL_PERSPECTIVE3D_PASS p3 footer write");Qt.quit()}
 }}
}
