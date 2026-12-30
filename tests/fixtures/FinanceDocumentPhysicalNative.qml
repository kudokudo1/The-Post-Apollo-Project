import QtQuick
import Quickshell
import "widgets"

ShellRoot {
 id:h
 property int phase:0
 property int ticks:0
 property int readySerial:0
 property int waitUntil:0
 property bool capturing:false
 property string selected:""
 FinanceW {
    id:shelf
    screen:Quickshell.screens[0]
    chassisTopY:100;dockCenterX:960
    keyboardActive:true;menuOpen:true
    onKeyboardOwnershipRequested:keyboardActive=true
    TextEdit{id:clipboardProbe;visible:false;textFormat:TextEdit.PlainText}
 }
 function find(i,pred){
    if(!i)return null;if(pred(i))return i;
    for(const c of i.children||[]){const v=find(c,pred);if(v)return v;}return null;
 }
 function named(name){return find(shelf.contentItem,i=>i.objectName===name);}
 function text(value){return find(shelf.contentItem,i=>i.visible&&i.text===value);}
 function action(value){return find(shelf.contentItem,i=>i.visible&&i.label===value);}
 function fragment(scope,prefix){
    return scope?.fragments?.find(f=>f&&f.admitted&&f.hitVisible&&f.renderedValue.startsWith(prefix))??null;
 }
 function guard(ok,msg){
    if(!ok){console.error("FINANCE_PHYSICAL_FAIL "+msg);Qt.callLater(()=>Qt.exit(1));}
    return ok;
 }
 function coords(item,x,y){
    const p=item.mapToItem(shelf.contentItem,x,y);
    return {x:Math.round(p.x+shelf.margins.left),y:Math.round(p.y+shelf.margins.top)};
 }
 function anchor(item,side){
    return coords(item,side==="left"?1:side==="right"?item.width-1:item.width/2,side==="left"?Math.min(item.height/2,8):side==="right"?Math.max(item.height/2,item.height-8):item.height/2);
 }
 function emitClick(item,button=272){
    if(!item||!item.visible||item.width<1||item.height<1)return false;
    const p=anchor(item,"center");h.waitUntil=h.ticks+8;
    console.info("FINANCE_POINTER_READY",JSON.stringify({serial:++h.readySerial,kind:"click",button:button,x:p.x,y:p.y}));
    return true;
 }
 function emitDrag(a,b){
    if(!a||!b||!a.source||!b.source)return false;
    const p=anchor(a.source,"left"),q=anchor(b.source,"right");h.waitUntil=h.ticks+10;
    console.info("FINANCE_POINTER_READY",JSON.stringify({serial:++h.readySerial,kind:"drag",x:p.x,y:p.y,endX:q.x,endY:q.y}));return true;
 }
 function capture(item,name,next){
    if(!item||!item.visible)return false;
    h.capturing=true;
    if(!item.grabToImage(img=>{
        if(!guard(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"capture "+name))return;
        h.capturing=false;h.phase=next;
    })){h.capturing=false;return false;}
    return true;
 }
 function copyMenu(scope){
    const popup=scope?.children.find(i=>i.popupMenu!==undefined)?.popupMenu;
    // A Qt Quick Popup is QObject-owned, not always inside the visual
    // descendants. Also examine the explicitly anchored window overlay.
    if(popup?.opened)return popup;
    const item=find(shelf.contentItem,i=>i.objectName==="postApolloTextAction_COPY"&&i.visible);
    if(item)return {opened:true,itemAt:index=>index===3?item:null};
    return null;
 }
 function copied(){clipboardProbe.text="";clipboardProbe.paste();return clipboardProbe.text===h.selected;}
 Timer {
    interval:250;repeat:true;running:true
    onTriggered:{
      if(++h.ticks>260){h.guard(false,"timeout phase "+h.phase);return;}
      if(h.capturing||h.ticks<h.waitUntil)return;
      const q=h.named("marketQuotaRealPane"),qs=h.named("financeQuotaDocumentSelection");
      const bank=h.named("financeBankingPane"),bs=h.named("bankingTransferDocumentSelection");
      switch(h.phase){
      case 0:
        if(h.emitClick(h.text("MARKET")))h.phase++;return;
      case 1:
        if(!h.guard(shelf.selectedMainMode==="market","actual MARKET pointer navigation"))return;
        if(h.emitClick(h.action("STOCKS")))h.phase++;return;
      case 2:{
        const b=h.action("QUOTA STATUS")??h.action("QUOTA");
        if(h.emitClick(b))h.phase++;return;
      }
      case 3:
        if(!q?.visible||!qs?.active)return;
        if(!h.guard(!h.named("marketStockUnderlyingRail")?.visible&&!h.named("marketStockUnderlyingScroll")?.enabled
             &&!h.named("marketStockCommandRail")?.enabled&&h.named("marketQuotaReaderViewport")?.acceptedButtons===Qt.NoButton,
             "actual quota owns input: hidden high-z underlying rail, disabled stock controls/viewport, mouse reader"))return;
        if(h.fragment(qs,"REFRESH LOCAL STATUS")&&h.fragment(qs,"LOCAL SQLITE RESERVATIONS"))h.capture(q,"quota-compact-idle",4);return;
      case 4:
        if(h.emitDrag(h.fragment(qs,"LOCAL SQLITE RESERVATIONS"),h.fragment(qs,"REFRESH LOCAL STATUS")))h.phase++;return;
      case 5:
        if(!h.guard(qs.selectedText.includes("LOCAL SQLITE")&&qs.selectedText.includes("REFRESH LOCAL STATUS"),
             "real compact compositor drag selected report: "+JSON.stringify(qs.selectedText)))return;
        if(!h.guard(q.visible,"stock page did not intercept click"))return;
        h.capture(q,"quota-compact-selection",6);return;
      case 6:
        shelf.requestSizeTick(38);h.waitUntil=h.ticks+6;h.phase++;return;
      case 7:
        if(!h.guard(!qs.selectedText.length,"real Finance chassis reflow clears prior selection"))return;
        if(h.fragment(qs,"LOCAL FREE API")&&h.fragment(qs,"REFRESH LOCAL STATUS"))h.capture(q,"quota-expanded-idle",8);return;
      case 8:
        if(h.emitDrag(h.fragment(qs,"LOCAL FREE API"),h.fragment(qs,"REFRESH LOCAL STATUS")))h.phase++;return;
      case 9:
        if(!h.guard(qs.selectedText.includes("LOCAL FREE API")&&qs.selectedText.includes("REFRESH LOCAL STATUS"),
             "real heading-to-control selection in expanded panel"))return;
        h.capture(q,"quota-expanded-selection",10);return;
      case 10:
        if(h.emitDrag(h.fragment(qs,"EODHD"),h.fragment(qs,"ALPHA VANTAGE")))h.phase++;return;
      case 11:
        if(!h.guard(qs.selectedText.includes("EODHD")&&qs.selectedText.includes("LOCAL RESERVED")&&qs.selectedText.includes("ALPHA VANTAGE")&&!qs.selectionDraftEligible,
             "real paired provider card cross-selection: "+JSON.stringify(qs.selectedText)))return;
        h.selected=qs.selectedText;
        if(h.emitClick(h.fragment(qs,"EODHD")?.source,273))h.phase++;return;
      case 12:{
        const m=h.copyMenu(qs);
        if(!m?.opened)return;
        if(h.emitClick(m.itemAt(3)))h.phase++;return;
      }
      case 13:
        if(!h.guard(h.copied(),"actual compositor context Copy exact report"))return;
        if(h.emitClick(h.named("marketQuotaBackButton")))h.phase++;return;
      case 14:
        if(!h.guard(!q.visible&&h.named("marketStockUnderlyingScroll")?.enabled&&h.named("marketStockCommandRail")?.enabled,
             "original Back restored underlying controls"))return;
        if(h.emitClick(h.text("BANKING")))h.phase++;return;
      case 15:
        if(!h.guard(shelf.selectedMainMode==="banking","real BANKING pointer navigation"))return;
        if(h.emitClick(h.action("TRANSFERS")))h.phase++;return;
      case 16:
        if(!bank?.visible||!bs?.active)return;
        if(h.emitClick(h.action("TRANSFER HELP // OPEN DEMO")))h.phase++;return;
      case 17:
        if(!h.named("financeTransferGuidePane")?.expanded)return;
        if(h.fragment(bs,"BANKING // TRANSFER ASSISTANT")&&h.fragment(bs,"GUIDANCE ONLY"))h.capture(bank,"transfer-idle",18);return;
      case 18:
        if(h.emitDrag(h.fragment(bs,"BANKING // TRANSFER ASSISTANT"),h.fragment(bs,"GUIDANCE ONLY")))h.phase++;return;
      case 19:
        if(!h.guard(bs.selectedText.includes("BANKING // TRANSFER ASSISTANT")&&bs.selectedText.includes("TRANSFER HELP // CLOSE DEMO")&&bs.selectedText.includes("GUIDANCE ONLY"),
             "actual Banking document compositor drag: "+JSON.stringify(bs.selectedText)))return;
        h.capture(bank,"transfer-selection",20);return;
      case 20:
        h.selected=bs.selectedText;
        if(h.emitClick(h.fragment(bs,"GUIDANCE ONLY")?.source,273))h.phase++;return;
      case 21:{
        const m=h.copyMenu(bs);if(!m?.opened)return;
        if(h.emitClick(m.itemAt(3)))h.phase++;return;
      }
      case 22:
        if(!h.guard(h.copied(),"actual Banking context Copy exact selection"))return;
        console.info("FINANCE_PHYSICAL_NATIVE_PASS compact=1 expanded=1 cards=1 banking=1 clipboard=2 real_controls=1 underlying_rail=1");Qt.quit();return;
      }
    }
 }
}
