import QtQuick
import QtTest
import Quickshell
import "modules" as Modules
ShellRoot{
 id:h
 property int step:0;property int ticks:0;property bool waiting:false
 readonly property var fixtureFile:({uri:"trash:///fixture-canonical-only",original:"/fixture-only/not-real",name:"Synthetic File",originLabel:"FIXTURE",reviewId:"fixture-file"})
 readonly property var fixtureCopy:({id:"fixture-copy",kind:"SAVED RESEARCH",state:"trashed",title:"Synthetic Copy",source:"FIXTURE",recordedAt:"2026-01-01"})
 Modules.Trash{id:panel;screen:Quickshell.screens[0];menuOpen:true;activeMode:"trash"}
 Item{id:probe;parent:panel.contentItem;visible:false;readonly property int renderer:GraphicsInfo.api;TestEvent{id:pointer}}
 function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const c of i.children||[]){const q=find(c,n);if(q)return q;}return null}
 function get(n){return find(panel.contentItem,n)}
 function check(ok,msg){if(!ok){console.error("NETWORK_TRASH_NATIVE_FAIL canonical",step,msg);Qt.exit(1)}return ok}
 function click(b,button=Qt.LeftButton){return b&&pointer.mouseClick(b,b.width/2,b.height/2,button,Qt.NoModifier,20)}
 function canonical(b){const glyph=find(b,"burnGlyph");return b&&b.legacyOwnerConfirmation&&!b.immediateBurnAllowed&&!b.showLabel&&glyph&&glyph.status===Image.Ready&&String(glyph.source).endsWith("/burn.svg")}
 function capture(b,name,next){waiting=true;b.grabToImage(img=>{if(!check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"actual paint capture"))return;waiting=false;step=next;})}
 function seed(){panel.items=[fixtureFile];panel.total=1;panel.indexReady=true;panel.lastError=false;panel.revision="a".repeat(64);panel.researchRows=[fixtureCopy];panel.researchRevision=7;panel.researchBinCount=1;panel.researchBinDigest="b".repeat(64)}
 Timer{interval:300;repeat:true;running:true;onTriggered:{
   if(waiting)return;if(++ticks>100){check(false,"timeout");return}
   if(panel.busy||panel.researchBusy||panel.archiveBusy||panel.archiveV2Busy)return;
   if(step===0){panel.trashViewFilter="all";seed();step++;return}
   if(step===1){const b=get("trashStoredBurn_file"),c=get("trashStoredBurn_record"),o=get("trashOpenBurn");if(!b||!c||!o)return;
      if(!check(canonical(b)&&canonical(c)&&canonical(o)&&click(b,Qt.RightButton)&&!panel.burnConfirmationOpen,"canonical file, copy, nav; right click refused"))return;
      capture(b,"trash-file-burn-idle",2);return}
   if(step===2){const b=get("trashStoredBurn_file");if(!check(click(b)&&panel.confirmMode==="item"&&panel.confirmUri===fixtureFile.uri&&panel.burnUiStage==="","actual exact file review, no writer"))return;step++;return}
   if(step===3){const b=get("trashBurnFinalReview");if(!b)return;if(!check(canonical(b),"canonical final review actual glyph"))return;
      pointer.mouseMove(b,b.width/2,b.height/2,20,Qt.NoButton,Qt.NoModifier);capture(b,"trash-final-burn-idle",4);return}
   if(step===4){const b=get("trashBurnFinalReview");if(!check(click(b)&&panel.researchBurnClickArmed&&panel.burnUiStage===""&&panel.pendingAction==="","first actual intentional confirmation only loads"))return;capture(b,"trash-final-burn-armed",5);return}
   if(step===5){if(!check(click(get("trashBurnCancel"))&&!panel.burnConfirmationOpen,"actual cancel before commit"))return;panel.activeMode="trash";seed();step++;return}
   if(step===6){const c=get("trashStoredBurn_record");if(!c)return;if(!check(canonical(c)&&click(c)&&panel.researchBurnId===fixtureCopy.id&&panel.researchBurnRevision===7&&panel.burnUiStage==="","exact managed copy review"))return;step++;return}
   if(step===7){if(!check(click(get("trashBurnCancel"))&&!panel.burnConfirmationOpen,"copy cancel"))return;panel.requestChassisSize("large");panel.activeMode="archive";panel.archiveFilter="bin";seed();step++;return}
   if(step===8){const a=get("trashArchiveBurnCopy");if(!a)return;if(!check(canonical(a),"canonical Archive copy"))return;capture(a,"trash-archive-burn-idle",9);return}
   if(step===9){const a=get("trashArchiveBurnCopy");if(!check(click(a)&&panel.researchBurnId===fixtureCopy.id,"Archive opens exact same copy review "+JSON.stringify({id:panel.researchBurnId,mode:panel.activeMode,available:a.available,geometry:[a.width,a.height],point:a.mapToItem(panel.contentItem,0,0)})))return;step++;return}
   if(step===10){if(!check(click(get("trashBurnCancel"))&&!panel.burnConfirmationOpen,"archive cancel"))return;panel.burnFilter="all";seed();step++;return}
   if(step===11){const b=get("trashBurnAll"),f=get("trashBurnList_file"),c=get("trashBurnList_record");if(!b||!f||!c)return;
      if(!check(canonical(f)&&canonical(c)&&canonical(b)&&click(b,Qt.RightButton)&&!panel.burnConfirmationOpen,"canonical Burn workspace rows and bulk right-click refusal"))return;capture(b,"trash-bulk-burn-idle",12);return}
   if(step===12){if(!check(click(get("trashBurnAll"))&&panel.confirmMode==="combined"&&panel.confirmCount===1&&panel.researchBurnCount===1&&panel.confirmRevision==="a".repeat(64)&&panel.researchBurnDigest==="b".repeat(64)&&panel.burnUiStage==="","exact combined review scope, no mutation"))return;step++;return}
   if(step===13){if(!check(click(get("trashBurnCancel"))&&!panel.burnConfirmationOpen&&panel.items.length===1&&panel.researchRows.length===1&&panel.burnUiStage==="","all synthetic data unchanged"))return;console.info("TRASH_BURN_RENDERER",probe.renderer);console.info("NETWORK_TRASH_NATIVE_PASS canonical file copy bulk archive");Qt.quit()}
 }}
}
