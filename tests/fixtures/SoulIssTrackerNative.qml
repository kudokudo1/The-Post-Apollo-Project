import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "widgets"
ShellRoot{
 id:h
 property int ticks:0
 property int step:0
 property bool busy:false
 property string utc:"2026-12-30T12:00:00"
 SoulArtboardDraft{id:d;documentWidth:2000;documentHeight:2000}
 SoulLayoutDraft{id:l}
 TestEvent{id:pointer}
 PanelWindow{
  screen:Quickshell.screens[0];anchors{top:true;left:true}
  implicitWidth:1000;implicitHeight:680;color:"#14101f"
  SoulArtboardViewport{id:v;width:310;height:310;doc:d}
  SoulWorkspaceSky{id:w;x:340;width:310;height:310;backgroundSpec:l.workspaceBackground;issEnabled:l.workspaceIssEnabled;issRetrySerial:l.workspaceIssRetrySerial;camera:({x:0,y:0,ox:0,oy:0,zoom:1});renderLeft:0;renderTop:0;documentWidth:300;documentHeight:300;board:null;boardWidth:0;boardHeight:0}
  SoulSkyGuideSettings{id:boardSettings;x:5;y:330;width:310;doc:d}
  SoulWorkspaceBackgroundSettings{id:workspaceSettings;x:340;y:330;width:310;draft:l}
 }
 function find(item,name){if(!item)return null;if(item.objectName===name)return item;for(const c of item.children||[]){const q=find(c,name);if(q)return q;}return null;}
 function check(ok,msg){if(!ok){console.error("SOUL_ISS_TRACKER_FAIL",msg);busy=true;Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(item){return !!item&&item.visible&&pointer.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function capture(item,name,next){busy=true;item.grabToImage(img=>{if(!check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"capture "+name))return;step=next;busy=false;});}
 function valid(r){return r?.issReceipt?.kind==="iss"&&r.issReceipt.norad===25544&&r.issReceipt.utc===utc+"Z"&&JSON.stringify(r.issReceipt.point)==="[0.48438,0.51042]"&&r.issReceipt.cacheStatus==="cached"||r?.issReceipt?.kind==="iss"&&r.issReceipt.norad===25544&&r.issReceipt.utc===utc+"Z"&&JSON.stringify(r.issReceipt.point)==="[0.48438,0.51042]"&&r.issReceipt.cacheStatus==="cached-fixed";}
 Timer{interval:300;running:true;repeat:true;onTriggered:{
  if(h.busy)return;if(++h.ticks>180){h.check(false,"timeout "+h.step+" "+h.find(v,"soulAstroGuideReader")?.issNotice);return;}
  if(h.step===0){
   d.boards={"square-1":{id:"square-1",x:500,y:500,width:300,height:300,metadata:{paperColor:null},skySeed:1,guideOpacity:40}};
   if(!h.check(d.setSkyGuide("fixed",25,-72,h.utc)&&l.setWorkspaceBackground({mode:"fixed",observer:"cpu",lat:25,lon:-72,utc:h.utc}),"synthetic accepted observers"))return;
   v.centerSelected();h.step++;return;
  }
  const r=h.find(v,"soulAstroGuideReader"),wr=w.reader,board=h.find(v,"soulArtboardTransparencyPreview"),workspace=h.find(w,"soulWorkspaceSkyPaint");
  if(h.step===1){if(h.ticks%20===0)console.warn("ISS_FIXTURE_WAIT",!!r,!!wr,!!board,!!workspace,r?.notice,r?.key,r?.receiptKey,r?.stars?.length,wr?.notice,wr?.key,wr?.receiptKey,wr?.stars?.length);if(!r||!wr||!board||!workspace||[r,wr].some(q=>q.pending||q.receiptKey!==q.key||!q.stars.length))return;
     if(!h.check(!r.issReceipt&&!wr.issReceipt&&!d.selectedBoard.skyIss&&!l.workspaceIssEnabled&&!h.find(boardSettings,"soulSkyIssDependencySetup").visible&&!h.find(workspaceSettings,"soulWorkspaceIssDependencySetup").visible,"default off; no ISS receipt or setup button"))return;h.capture(board,"iss-board-off",2);return;}
  if(h.step===2){h.capture(workspace,"iss-workspace-off",3);return;}
  if(h.step===3){const boardToggle=h.find(boardSettings,"soulSkyIssToggle"),workspaceToggle=h.find(workspaceSettings,"soulWorkspaceIssToggle");
     if(!h.check(h.click(boardToggle)&&h.click(workspaceToggle)&&d.selectedBoard.skyIss===true&&l.workspaceIssEnabled===true&&h.find(boardSettings,"soulSkyIssDependencySetup").visible&&h.find(workspaceSettings,"soulWorkspaceIssDependencySetup").visible,"actual two independent Settings toggles and shared dependency setup"))return;h.step++;return;}
  if(h.step===4){if(h.ticks%20===0)console.warn("ISS_FIXTURE_RECEIPT_WAIT",r?.issNotice,JSON.stringify(r?.issReceipt),wr?.issNotice,JSON.stringify(wr?.issReceipt));if(!h.valid(r)||!h.valid(wr))return;
     if(!h.check(JSON.stringify(board.astroIss)===JSON.stringify(r.issReceipt)&&JSON.stringify(workspace.iss)===JSON.stringify(wr.issReceipt)&&d.exportSnapshot(d.selectedId).skyIss===true,"actual typed receipt shared by real painters and durable board choice"))return;
     h.capture(board,"iss-board-on",5);return;}
  if(h.step===5){h.capture(workspace,"iss-workspace-on",6);return;}
  if(h.step===6){if(!h.check(h.click(h.find(workspaceSettings,"soulWorkspaceIssToggle"))&&!l.workspaceIssEnabled&&d.selectedBoard.skyIss===true,"workspace toggle independent"))return;h.step++;return;}
  if(h.step===7){if(wr.issReceipt)return;if(!h.check(d.setSkyGuide("fixed",0,0,h.utc),"different synthetic observer"))return;h.step++;return;}
  if(h.step===8){if(!r.issReceipt||r.issReceipt.utc!==h.utc+"Z"||r.issReceipt.point!==null)return;
     if(!h.check(r.issReceipt.aboveHorizon===false&&r.issReceipt.altitude<0,"actual below horizon hidden"))return;
     d.setSkyGuide("random");l.setWorkspaceBackground({mode:"random"});h.step++;return;}
  if(h.step===9){if(!h.check(!v.guideIss&&(!w.reader||!w.reader.issReceipt),"random has no satellite receipt"))return;h.busy=true;console.warn("SOUL_ISS_TRACKER_PASS");Qt.quit();}
 }}
}
