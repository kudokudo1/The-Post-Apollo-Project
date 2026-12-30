import QtQuick
import Quickshell
import Quickshell.Wayland
import "components" as Shared
import "widgets/forest/ui2" as ForestUI
ShellRoot{
 id:h
 property int phase:0
 property int ticks:0
 property int serial:0
 property int waitUntil:0
 property bool capturing:false
 property int sends:0
 property int actions:0
 property var syntheticFrame:({rows:[],state:{status:"ACCEPTED",localOutcome:"UNKNOWN_HOLD",provisional:true}})
 property var syntheticOwner:({read:function(sub,lease){return h.syntheticFrame;}})
 readonly property string complex:"## Exact source\r\n\r\n- [visible label](https://example.invalid/hidden)\n- café Ω\n\nTrailing spaces  "
 readonly property string second:"Second **source**\nwith exact trailing newline.\n"
 readonly property string finalTail:"Final owner-supplied café Ω\n\ntrailing spaces  "
 PanelWindow{
  id:w
  screen:Quickshell.screens[0]
  anchors{top:true;left:true}
  margins{top:100;left:100}
  implicitWidth:620;implicitHeight:650
  WlrLayershell.layer:WlrLayer.Overlay
  WlrLayershell.keyboardFocus:WlrKeyboardFocus.OnDemand
  color:"transparent"
  Shared.ConversationFeed{
   id:feed
   anchors.fill:parent
   visible:h.phase<15
   transcriptExportEnabled:true
   conversation:({id:"private-synthetic-room",displayNameInProfile:"Synthetic selected room"})
   messageTextFormat:Text.MarkdownText
   richMessageActions:true
   messages:[
    {direction:"incoming",body:h.complex,ordinal:7,authorId:"not-exported-private-meta"},
    {direction:"outgoing",body:h.second,ordinal:8,secret:"not-exported-private-meta"}
   ]
   onSendRequested:(id,text)=>h.sends++
   onMessageActionRequested:(action,message,value)=>h.actions++
  }
  ForestUI.SharedConversationClient {
   id:client
   anchors.fill:parent
   visible:h.phase>=15
   ownerClient:h.syntheticOwner
   subscription:({epoch:1})
  }
  TextEdit{id:clipboard;visible:false;textFormat:TextEdit.PlainText}
 }
 function guard(ok,msg){if(!ok){console.error("FINANCE_PHYSICAL_FAIL "+msg);Qt.callLater(()=>Qt.exit(1));}return ok}
 function find(item,predicate){if(!item)return null;if(predicate(item))return item;for(const c of item.children||[]){const x=find(c,predicate);if(x)return x;}return null}
 function currentFeed(){return h.phase>=15?client.feed:feed}
 function body(n){const list=find(currentFeed(),i=>i.objectName==="conversationMessages");return find(list?.itemAtIndex(n),i=>i.objectName==="conversationMessageBody")}
 function fragment(n){return currentFeed().transcriptSelection.fragments.find(f=>f?.admitted&&f.hitVisible&&f.sequence===n)}
 function point(item,x,y){const p=item.mapToItem(w.contentItem,x,y);return{x:Math.round(p.x+w.margins.left),y:Math.round(p.y+w.margins.top)}}
 function emit(kind,p,extra){h.waitUntil=h.ticks+9;console.info("FINANCE_POINTER_READY",JSON.stringify(Object.assign({serial:++h.serial,kind:kind,x:p.x,y:p.y},extra)))}
 function click(item,x,y,button=272){if(!item?.visible)return false;emit("click",point(item,x,y),{button:button});return true}
 function drag(a,b){const p=point(a.source,1,Math.min(a.source.height/2,8)),q=point(b.source,b.source.width-1,b.source.height/2);emit("drag",p,{endX:q.x,endY:q.y})}
 function key(k){emit("key",{x:0,y:0},{key:k})}
 function menu(){return currentFeed().transcriptSelection.children.find(i=>i.popupMenu!==undefined)?.popupMenu}
 function action(label){const m=menu();if(!m?.opened)return null;for(let i=0;i<m.count;i++){const item=m.itemAt(i);if(item?.text===label)return item}return null}
 function capture(name,next){h.capturing=true;feed.grabToImage(img=>{guard(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"capture");h.capturing=false;h.phase=next})}
 function paste(){clipboard.text="";clipboard.paste();return clipboard.text}
 function sentinel(){clipboard.text="private fixture sentinel";clipboard.selectAll();clipboard.copy();clipboard.clear()}
 function transcript(){try{return JSON.parse(paste())}catch(_){return null}}
 Timer{interval:250;repeat:true;running:true;onTriggered:{
  if(++h.ticks>260){guard(false,"timeout phase "+h.phase);return}
  if(h.capturing||h.ticks<h.waitUntil)return;
  const scope=feed.transcriptSelection;
  switch(h.phase){
  case 0:
   if(!body(0))return;
   if(!guard(feed.transcriptExportReady&&!scope.active,"complex Markdown admits explicit transcript but not literal selection"))return;
   sentinel();if(click(body(0),9,8,273))h.phase++;return;
  case 1:{
   const item=action("COPY LOADED TRANSCRIPT");
   if(!item)return;
   if(!guard(paste()==="private fixture sentinel","opening menu never writes clipboard"))return;
   if(!guard(!action("OPEN IN NOTES")&&!action("ASK CHERRY"),"no external handoff"))return;
   capture("transcript-menu",2);return;
  }
  case 2:if(click(action("COPY LOADED TRANSCRIPT"),32,12))h.phase++;return;
  case 3:{
   const out=transcript();
   if(!guard(out?.format==="post-apollo.loaded-transcript"&&out.version===1&&out.coverage==="loaded-model-only"
      &&JSON.stringify(out.turns)===JSON.stringify([
       {index:1,direction:"incoming",body:complex,sourceOrdinal:7},
       {index:2,direction:"outgoing",body:second,sourceOrdinal:8}])
      &&!JSON.stringify(out).includes("not-exported-private-meta")&&!JSON.stringify(out).includes("private-synthetic-room"),
      "exact structured source turns without guessed speaker or opaque metadata"))return;
   feed.messageTextFormat=Text.PlainText;feed.richMessageActions=false;
   feed.transcriptUserAssistantRoles=true;
   feed.messages=[{direction:"outgoing",body:"First café."},{direction:"incoming",body:"Second Ω."}];h.waitUntil=h.ticks+4;h.phase++;return;
  }
  case 4:if(fragment(0)&&fragment(1)){drag(fragment(0),fragment(1));h.phase++;}return;
  case 5:
   if(!guard(scope.selectedText==="First café.\nSecond Ω.","literal document selection unchanged"))return;
   sentinel();key(46);h.phase++;return;
  case 6:
   if(!guard(paste()==="First café.\nSecond Ω.","literal Ctrl+C unchanged"))return;
   if(click(body(0),8,8,273))h.phase++;return;
  case 7:
   if(!guard(!!action("COPY"),"selected menu still includes literal Copy"))return;
   if(click(action("COPY LOADED TRANSCRIPT"),32,12))h.phase++;return;
  case 8:{
   const out=transcript();
   if(!guard(JSON.stringify(out?.turns)===JSON.stringify([
       {index:1,direction:"outgoing",body:"First café.",role:"user"},
       {index:2,direction:"incoming",body:"Second Ω.",role:"assistant"}]),"host-declared exact user/assistant roles"))return;
   feed.showComposer=false;feed.sendEnabled=false;feed.streamingTailEnabled=true;
   feed.messages=[{direction:"outgoing",body:"Prompt"},{direction:"incoming",body:"Initial partial"}];
   feed.transcriptSettledTail=false;
   if(!guard(feed.updateStreamingTail(feed.effectiveScope,finalTail),"owner supplied streamed tail"))return;
   sentinel();
   if(!guard(!feed.transcriptExportReady&&!feed.copyLoadedTranscript()&&paste()==="private fixture sentinel","provisional stream cannot copy"))return;
   feed.transcriptSettledTail=true;h.waitUntil=h.ticks+4;h.phase++;return;
  }
  case 9:
   if(!guard(feed.transcriptExportReady,"owner settled tail admitted"))return;
   if(click(body(1),8,8,273))h.phase++;return;
  case 10:if(click(action("COPY LOADED TRANSCRIPT"),32,12))h.phase++;return;
  case 11:{
   const out=transcript();
   if(!guard(out?.turns[1]?.body===finalTail&&out.turns[0].body==="Prompt"&&!JSON.stringify(out).includes("Initial partial"),"exact final owner-supplied full tail, never initial placeholder"))return;
   feed.messages=[{direction:"incoming",body:"Transient",transient:true}];
   if(!guard(!feed.transcriptExportReady&&!feed.copyLoadedTranscript(),"transient row refused"))return;
   feed.messages=[{direction:"unknown",body:"Malformed row"}];
   if(!guard(!feed.transcriptExportReady&&!feed.copyLoadedTranscript(),"unknown speaker direction refused"))return;
   feed.messages=[{direction:"incoming",body:"Stable"}];h.waitUntil=h.ticks+4;h.phase++;return;
  }
  case 12:
   sentinel();if(click(body(0),8,8,273))h.phase++;return;
  case 13:
   if(!action("COPY LOADED TRANSCRIPT"))return;
   feed.transcriptExportEnabled=false;h.waitUntil=h.ticks+4;h.phase++;return;
  case 14:
   if(!guard(!menu()?.opened&&!feed.copyLoadedTranscript()&&paste()==="private fixture sentinel","revoked admission closes menu and preserves clipboard"))return;
   if(!guard(h.sends===0&&h.actions===0&&!scope.selectedTextDraftHandoff,"no send or external action"))return;
   h.syntheticFrame={rows:[{direction:"outgoing",body:"Actual host prompt"},{direction:"incoming",body:"Actual host partial"}],
       state:{status:"ACCEPTED",localOutcome:"UNKNOWN_HOLD",provisional:true}};
   h.phase=15;client.refresh();h.waitUntil=h.ticks+4;return;
  case 15:
   if(!guard(!client.feed.transcriptExportReady&&!client.feed.copyLoadedTranscript(),"actual SharedConversationClient provisional owner refuses"))return;
   h.syntheticFrame={rows:[{direction:"outgoing",body:"Actual host prompt"},{direction:"incoming",body:"Actual host partial and exact committed end"}],
       state:{status:"LOCAL_COMMITTED",localOutcome:"COMMITTED_LOCAL",provisional:false}};
   client.refresh();h.waitUntil=h.ticks+4;h.phase++;return;
  case 16:
   if(!guard(client.feed.transcriptExportReady,"actual SharedConversationClient committed owner allows"))return;
   if(click(body(1),8,8,273))h.phase++;return;
  case 17:
   if(click(action("COPY LOADED TRANSCRIPT"),32,12))h.phase++;return;
  case 18:{
   const out=transcript();
   if(!guard(out?.turns.length===2&&out.turns[0].role==="user"&&out.turns[1].role==="assistant"
       &&out.turns[1].body==="Actual host partial and exact committed end","actual host clipboard exact committed projection"))return;
   console.info("FINANCE_PHYSICAL_NATIVE_PASS transcript=1 exact_source=1 literal_copy=1 settled_tail=1 refusals=4 actual_host=1 no_external=1");Qt.quit();return;
  }
  }
 }}
}
