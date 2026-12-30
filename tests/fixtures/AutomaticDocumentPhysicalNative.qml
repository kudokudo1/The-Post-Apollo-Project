import QtQuick
import Quickshell
import "widgets"

ShellRoot{
 id:h
 property int phase:0
 property int ticks:0
 property int serial:0
 property int waitUntil:0
 property bool capturing:false
 property string selected:""
 FinanceW{
    id:finance
    screen:Quickshell.screens[0];chassisTopY:100;dockCenterX:960
    keyboardActive:true;menuOpen:true;customSizeTick:38
    onKeyboardOwnershipRequested:keyboardActive=true
    TextEdit{id:financeClipboard;visible:false;textFormat:TextEdit.PlainText}
 }
 TomographW{
    id:tomo
    screen:Quickshell.screens[0];selectedServiceId:"tomograph-self"
    chassisLevel:"expanded"
    TextEdit{id:tomoClipboard;visible:false;textFormat:TextEdit.PlainText}
 }
 function find(i,predicate){
    if(!i)return null;if(predicate(i))return i;
    for(const c of i.children||[]){const v=find(c,predicate);if(v)return v;}return null;
 }
 function frame(w,name){return find(w.contentItem,i=>i.widgetName===name&&i.documentSelectionBoundary===true);}
 function frag(scope,prefix){return scope?.fragments?.find(f=>f&&f.admitted&&f.hitVisible&&f.renderedValue.startsWith(prefix))??null;}
 function button(w,label){return find(w.contentItem,i=>i.visible&&i.label===label);}
 function text(w,label){return find(w.contentItem,i=>i.visible&&i.text===label);}
 function guard(ok,msg){if(!ok){console.error("FINANCE_PHYSICAL_FAIL "+msg);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function point(w,item,side){
    const p=item.mapToItem(w.contentItem,side==="left"?1:side==="right"?item.width-1:item.width/2,item.height/2);
    const y=w===tomo?w.screen.height-w.implicitHeight-w.margins.bottom:w.margins.top;
    return {x:Math.round(p.x+w.margins.left),y:Math.round(p.y+y)};
 }
 function emitClick(w,item,code=272){
    if(!item?.visible||item.width<1||item.height<1)return false;
    const p=point(w,item,"center");h.waitUntil=h.ticks+8;
    console.info("FINANCE_POINTER_READY",JSON.stringify({serial:++h.serial,kind:"click",button:code,x:p.x,y:p.y}));return true;
 }
 function emitKey(key){
    h.waitUntil=h.ticks+8;
    console.info("FINANCE_POINTER_READY",JSON.stringify({serial:++h.serial,kind:"key",key:key,x:0,y:0}));
 }
 function emitDrag(w,a,b){
    if(!a?.source||!b?.source)return false;
    const p=point(w,a.source,"left"),q=point(w,b.source,"right");h.waitUntil=h.ticks+10;
    console.info("FINANCE_POINTER_READY",JSON.stringify({serial:++h.serial,kind:"drag",x:p.x,y:p.y,endX:q.x,endY:q.y}));return true;
 }
 function capture(item,name,next){
    if(!item?.visible)return false;h.capturing=true;
    if(!item.grabToImage(img=>{
        if(!guard(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"capture "+name))return;
        h.capturing=false;h.phase=next;
    })){h.capturing=false;return false;}return true;
 }
 function copyItem(w){
    const root=frame(w,w===tomo?"TOMOGRAPH":"FINANCE");
    const scope=root?.documentSelectionOwner;
    const ctx=scope?.children.find(i=>i.textTarget!==undefined);
    if(ctx?.popupMenu?.opened)return ctx.popupMenu.itemAt(3);
    return find(w.contentItem,i=>i.visible&&i.objectName==="postApolloTextAction_COPY");
 }
 function copied(editor){editor.text="";editor.paste();return editor.text===h.selected;}
 Timer{interval:250;repeat:true;running:true
 onTriggered:{
    if(++h.ticks>220){h.guard(false,"automatic matrix timeout phase "+h.phase);return;}
    if(h.capturing||h.ticks<h.waitUntil)return;
    const ff=h.frame(finance,"FINANCE"),fs=ff?.documentSelectionOwner;
    const tf=h.frame(tomo,"TOMOGRAPH"),ts=tf?.documentSelectionOwner;
    switch(h.phase){
    case 0:if(h.emitClick(finance,h.text(finance,"MARKET")))h.phase++;return;
    case 1:
        if(!h.guard(finance.selectedMainMode==="market","real Market mode"))return;
        if(fs?.automaticScope&&h.frag(fs,"POLYMARKET // EXPLORER")&&h.frag(fs,"REFRESH"))h.capture(ff,"automatic-finance-idle",2);return;
    case 2:if(h.emitDrag(finance,h.frag(fs,"POLYMARKET // EXPLORER"),h.frag(fs,"REFRESH")))h.phase++;return;
    case 3:
        if(!h.guard(fs.selectedText.includes("POLYMARKET // EXPLORER")&&fs.selectedText.includes("REFRESH"),
            "unconverted native GohuText heading+ordinary ActionButton dragged: "+JSON.stringify(fs.selectedText)))return;
        h.selected=fs.selectedText;h.capture(ff,"automatic-finance-selection",4);return;
    case 4:if(h.emitClick(finance,h.frag(fs,"POLYMARKET // EXPLORER")?.source,273))h.phase++;return;
    case 5:if(h.emitClick(finance,h.copyItem(finance)))h.phase++;return;
    case 6:
        if(!h.guard(h.copied(financeClipboard),"actual full Finance automatic context clipboard"))return;
        financeClipboard.text="PRIVATE FIXTURE CLIPBOARD SENTINEL";financeClipboard.selectAll();financeClipboard.copy();
        h.emitKey(46);h.phase=60;return;
    case 60:
        if(!h.guard(h.copied(financeClipboard),"physical Ctrl+C exact"))return;
        h.emitKey(30);h.phase=61;return;
    case 61:
        if(!h.guard(fs.selectedText.includes("MARKET")&&fs.selectedText.includes("POLYMARKET // EXPLORER")&&fs.selectedText.includes("REFRESH"),"physical Ctrl+A document scope"))return;
        console.info("RED_PHYSICAL_CTRL_A",fs.selectedText.length);
        h.selected=fs.selectedText;h.emitKey(46);h.phase=62;return;
    case 62:
        if(!h.guard(h.copied(financeClipboard),"physical Ctrl+A/C exact"))return;
        if(h.emitClick(finance,h.button(finance,"STOCKS")))h.phase=7;return;
    case 7:
        if(!h.guard(!!h.button(finance,"QUOTA STATUS")&&!fs.selectedText.length,"actual ordinary Stock action still opens and clears document selection"))return;
        finance.menuOpen=false;tomo.menuOpen=true;h.waitUntil=h.ticks+5;h.phase++;return;
    case 8:
        if(ts?.automaticScope&&h.frag(ts,"PURPOSE")&&h.frag(ts,"AVAILABLE INSTRUMENTS"))h.capture(tf,"automatic-tomograph-idle",9);return;
    case 9:if(h.emitDrag(tomo,h.frag(ts,"PURPOSE"),h.frag(ts,"AVAILABLE INSTRUMENTS")))h.phase++;return;
    case 10:
        if(!h.guard(ts.selectedText.includes("PURPOSE")&&ts.selectedText.includes("Records reported service activity")&&ts.selectedText.includes("AVAILABLE INSTRUMENTS"),
             "actual shared Tomograph viewport automatic cross-card drag: "+JSON.stringify(ts.selectedText)))return;
        h.selected=ts.selectedText;h.capture(tf,"automatic-tomograph-selection",11);return;
    case 11:if(h.emitClick(tomo,h.frag(ts,"PURPOSE")?.source,273))h.phase++;return;
    case 12:if(h.emitClick(tomo,h.copyItem(tomo)))h.phase++;return;
    case 13:
        if(!h.guard(h.copied(tomoClipboard),"actual full Tomograph automatic context clipboard"))return;
        console.info("FINANCE_PHYSICAL_NATIVE_PASS automatic_shared=1 finance_unconverted=1 tomograph=1 clipboard=4 actual_click=1 physical_keyboard=1");Qt.quit();return;
    }
 }}
}
