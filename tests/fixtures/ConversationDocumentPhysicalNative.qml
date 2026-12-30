import QtQuick
import Quickshell
import Quickshell.Wayland
import "components" as Shared

ShellRoot{
 id:h
 property int phase:0
 property int ticks:0
 property int serial:0
 property int waitUntil:0
 property string expected:""
 property int sent:0
 property int links:0
 property string linkValue:""
 property bool capturing:false
 property var tailBefore:null
 property real scrollBefore:0
 PanelWindow{
  id:w
  screen:Quickshell.screens[0]
  anchors{top:true;left:true}
  margins{top:100;left:100}
  implicitWidth:620;implicitHeight:620
  WlrLayershell.layer:WlrLayer.Overlay
  WlrLayershell.keyboardFocus:WlrKeyboardFocus.OnDemand
  color:"transparent"
  Shared.ConversationFeed{
   id:feed
   anchors.fill:parent
   conversation:({id:"synthetic",displayNameInProfile:"Synthetic conversation"})
   messages:[{direction:"incoming",body:"First synthetic café message."},{direction:"outgoing",body:"Second synthetic Ω message."},{direction:"incoming",body:"Third synthetic message."}]
   onSendRequested:(id,text)=>h.sent++
   onMessageActionRequested:(action,message,value)=>{if(action==="LINK"){h.links++;h.linkValue=value;}}
  }
  TextEdit{id:clipboard;visible:false;textFormat:TextEdit.PlainText}
 }
 function find(item,predicate){
  if(!item)return null;if(predicate(item))return item;
  for(const c of item.children||[]){const out=find(c,predicate);if(out)return out;}return null;
 }
 function guard(ok,msg){if(!ok){console.error("FINANCE_PHYSICAL_FAIL "+msg);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function point(item,x,y){const p=item.mapToItem(w.contentItem,x,y);return{x:Math.round(p.x+w.margins.left),y:Math.round(p.y+w.margins.top)};}
 function click(item,x,y,button=272){if(!item?.visible)return false;const p=point(item,x,y);h.waitUntil=h.ticks+8;console.info("FINANCE_POINTER_READY",JSON.stringify({serial:++h.serial,kind:"click",button:button,x:p.x,y:p.y}));return true;}
 function drag(a,b){if(!a?.source||!b?.source)return false;const p=point(a.source,1,Math.min(a.source.height/2,8)),q=point(b.source,b.source.width-1,b.source.height/2);h.waitUntil=h.ticks+10;console.info("FINANCE_POINTER_READY",JSON.stringify({serial:++h.serial,kind:"drag",x:p.x,y:p.y,endX:q.x,endY:q.y}));return true;}
 function wheel(item){
  const p=point(item,item.width/2,item.height/2);h.waitUntil=h.ticks+12;
  console.info("FINANCE_POINTER_READY",JSON.stringify({serial:++h.serial,kind:"wheel",delta:-120,x:p.x,y:p.y}));
 }
 function key(k){h.waitUntil=h.ticks+8;console.info("FINANCE_POINTER_READY",JSON.stringify({serial:++h.serial,kind:"key",key:k,x:0,y:0}));}
 function fragment(n){return feed.transcriptSelection.fragments.find(f=>f?.admitted&&f.hitVisible&&f.sequence===n);}
 function capture(name,next){h.capturing=true;feed.grabToImage(img=>{h.guard(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"capture");h.capturing=false;h.phase=next;});}
 function copied(){clipboard.text="";clipboard.paste();return clipboard.text===h.expected;}
 Timer{interval:250;repeat:true;running:true;onTriggered:{
  if(++h.ticks>220){h.guard(false,"timeout phase "+h.phase);return;}
  if(h.capturing||h.ticks<h.waitUntil)return;
  const scope=feed.transcriptSelection;
  const list=h.find(feed,i=>i.objectName==="conversationMessages");
  const input=h.find(feed,i=>i.objectName==="conversationInput");
  switch(h.phase){
  case 0:if(h.fragment(0)&&h.fragment(1)&&h.fragment(2))h.capture("feed-idle",1);return;
  case 1:if(h.drag(h.fragment(0),h.fragment(2)))h.phase++;return;
  case 2:
    if(!h.guard(scope.selectedText==="First synthetic café message.\nSecond synthetic Ω message.\nThird synthetic message.","whole cross-bubble exact "+JSON.stringify(scope.selectedText)))return;
    if(!h.guard(!scope.selectionDraftEligible&&!scope.selectedTextDraftHandoff,"private no route"))return;
    h.expected=scope.selectedText;h.capture("feed-selection",3);return;
  case 3:
    if(h.click(h.fragment(0)?.source,8,8,273))h.phase++;return;
  case 4:{
    const menu=scope.children.find(i=>i.popupMenu!==undefined)?.popupMenu;
    if(menu?.opened&&h.click(menu.itemAt(3),32,12))h.phase++;return;
  }
  case 5:
    if(!h.guard(h.copied(),"context Copy exact"))return;
    clipboard.text="synthetic sentinel";clipboard.selectAll();clipboard.copy();h.key(46);h.phase++;return;
  case 6:
    if(!h.guard(h.copied(),"Ctrl+C replaces sentinel"))return;
    if(h.click(input,8,8))h.phase++;return;
  case 7:
    if(!h.guard(input.activeFocus&&!scope.selectedText.length&&h.sent===0,"composer focus and no send"))return;
    input.text="unsent draft";h.key(30);h.phase++;return;
  case 8:
    if(!h.guard(input.selectedText==="unsent draft"&&!scope.selectedText.length&&h.sent===0,"composer owns Ctrl+A"))return;
    feed.messages=[{direction:"incoming",body:"Replacement conversation synthetic."}];h.waitUntil=h.ticks+3;h.phase++;return;
  case 9:
    if(!h.guard(!scope.selectedText.length,"model reset clears selection"))return;
    feed.showComposer=false;feed.sendEnabled=false;feed.streamingTailEnabled=true;
    feed.messages=[{direction:"incoming",body:"Earlier synthetic."},{direction:"incoming",body:"Streaming synthetic."}];h.waitUntil=h.ticks+4;h.phase=90;return;
  case 90:
    if(!h.fragment(0)||!h.fragment(1))return;
    h.tailBefore=list.itemAtIndex(1);if(h.drag(h.fragment(0),h.fragment(1)))h.phase++;return;
  case 91:
    if(!h.guard(scope.selectedText.includes("Streaming synthetic."),"selected stable streaming row"))return;
    if(!h.guard(feed.updateStreamingTail(feed.effectiveScope,"Updated synthetic stream."),"stream tail accepted"))return;
    h.waitUntil=h.ticks+4;h.phase++;return;
  case 92:
    if(!h.guard(!scope.selectedText.length&&list.itemAtIndex(1)===h.tailBefore,"stream invalidates selection without recreating tail"))return;
    feed.streamingTailEnabled=false;
    feed.messages=Array.from({length:40},(_,i)=>({direction:"incoming",body:"Synthetic row "+i}));h.waitUntil=h.ticks+5;h.phase++;return;
  case 93:
    h.scrollBefore=list.contentY;h.wheel(list);h.phase++;return;
  case 94:
    if(!h.guard(list.contentY<h.scrollBefore,"actual wheel scroll remains"))return;
    if(!h.guard(!scope.selectedText.length&&scope.admitted().every(f=>f.hitVisible),"offscreen recycled rows not admitted"))return;
    feed.messageTextFormat=Text.RichText;feed.richMessageActions=true;feed.messages=[{direction:"incoming",body:"<span style='font-weight:normal'><a href='https://example.invalid/synthetic'>Synthetic link</a></span>"}];h.waitUntil=h.ticks+4;h.phase=10;return;
  case 10:{
    if(!h.guard(!scope.active&&!scope.selectedText.length,"unsupported rich styling intentionally not admitted"))return;
    const body=h.find(list,i=>i.objectName==="conversationMessageBody");
    if(body&&h.click(body,10,body.height/2))h.phase++;return;
  }
  case 11:
    if(!h.guard(h.links===1&&h.linkValue==="https://example.invalid/synthetic"&&h.sent===0,"actual rich link still emits original action"))return;
    console.info("FINANCE_PHYSICAL_NATIVE_PASS conversation=1 local_only=1 composer=1 rich_link=1 clipboard=2");Qt.quit();return;
  }
 }}
}
