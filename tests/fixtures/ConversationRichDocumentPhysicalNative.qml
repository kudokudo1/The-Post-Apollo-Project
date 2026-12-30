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
 property bool capturing:false
 property int links:0
 property string linkValue:""
 property string expected:""
 readonly property string firstPlain:"Alpha bold and visible link plus italic, wrapped through another line of synthetic chat."
 readonly property string secondPlain:"Second café Ω message."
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
   conversation:({id:"synthetic",displayNameInProfile:"Synthetic rich conversation"})
   messageTextFormat:Text.MarkdownText
   richMessageActions:true
   messages:[{direction:"incoming",body:"Alpha **bold** and [visible link](https://example.invalid/hidden-target) plus *italic*, wrapped through another line of synthetic chat."},{direction:"outgoing",body:"Second *café* Ω message."}]
   onMessageActionRequested:(action,message,value)=>{if(action==="LINK"){h.links++;h.linkValue=value;}}
  }
  TextEdit{id:clipboard;visible:false;textFormat:TextEdit.PlainText}
 }
 function guard(ok,msg){if(!ok){console.error("FINANCE_PHYSICAL_FAIL "+msg);Qt.callLater(()=>Qt.exit(1));}return ok}
 function frag(n){return feed.transcriptSelection.fragments.find(f=>f?.admitted&&f.hitVisible&&f.sequence===n)}
 function point(item,x,y){const p=item.mapToItem(w.contentItem,x,y);return{x:Math.round(p.x+w.margins.left),y:Math.round(p.y+w.margins.top)}}
 function emit(kind,p,extra){h.waitUntil=h.ticks+10;console.info("FINANCE_POINTER_READY",JSON.stringify(Object.assign({serial:++h.serial,kind:kind,x:p.x,y:p.y},extra)))}
 function caret(f,offset){const r=f.preciseEditor.positionToRectangle(offset);return point(f.preciseEditor,r.x,r.y+r.height/2)}
 function click(item,x,y,button=272){if(!item?.visible)return false;emit("click",point(item,x,y),{button:button});return true}
 function drag(a,start,b,end){const p=caret(a,start),q=caret(b,end);emit("drag",p,{endX:q.x,endY:q.y})}
 function key(k){emit("key",{x:0,y:0},{key:k})}
 function capture(name,next){h.capturing=true;feed.grabToImage(img=>{guard(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"capture");h.capturing=false;h.phase=next})}
 function copied(){clipboard.text="";clipboard.paste();return clipboard.text===h.expected}
 Timer{interval:250;repeat:true;running:true;onTriggered:{
  if(++h.ticks>240){guard(false,"timeout phase "+h.phase);return}
  if(h.capturing||h.ticks<h.waitUntil)return;
  const scope=feed.transcriptSelection;
  const a=frag(0),b=frag(1);
  switch(h.phase){
  case 0:
   if(!a||!b)return;
   if(!guard(a.renderedValue===firstPlain&&b.renderedValue===secondPlain&&a.precise&&b.precise&&a.source.contentHeight>25,"proved wrapped Markdown visible mapping "+JSON.stringify([a.renderedValue,b.renderedValue])))return;
   h.capturing=true;
   // Compare actual original wrapped Text and native document before
   // selecting; the proof image itself must not alter the user's paint.
   a.source.grabToImage(src=>{
    guard(src.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/rich-source.png"),"source capture");
    a.preciseEditor.opacity=1;
    a.preciseEditor.grabToImage(edit=>{
     guard(edit.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/rich-probe.png"),"probe capture");
     a.preciseEditor.opacity=Qt.binding(()=>a.richPaintActive?1:0);
     h.capturing=false;h.capture("rich-idle",1);
    });
   });return;
  case 1:
   drag(a,firstPlain.indexOf("visible"),b,secondPlain.length);h.phase++;return;
  case 2:
   h.expected=firstPlain.substring(firstPlain.indexOf("visible"))+"\n"+secondPlain;
   if(!guard(scope.selectedText===h.expected&&h.links===0&&!scope.selectionDraftEligible&&!scope.selectedTextDraftHandoff,"link-start drag copies only visible substring "+JSON.stringify(scope.selectedText)))return;
   if(!guard(a.richPaintActive&&b.richPaintActive,"actual native selected paint"))return;
   capture("rich-selection",3);return;
  case 3:{
   const r=a.preciseEditor.positionToRectangle(firstPlain.indexOf("visible")+2);
   if(click(a.source,r.x,r.y+r.height/2,273))h.phase++;return;
  }
  case 4:{
   const menu=scope.children.find(i=>i.popupMenu!==undefined)?.popupMenu;
   if(menu?.opened&&click(menu.itemAt(3),24,12))h.phase++;return;
  }
  case 5:
   if(!guard(copied(),"local context clipboard exact"))return;
   clipboard.text="synthetic sentinel";clipboard.selectAll();clipboard.copy();key(30);h.phase++;return;
  case 6:
   h.expected=firstPlain+"\n"+secondPlain;
   if(!guard(scope.selectedText===h.expected,"Ctrl+A exact rendered rich document"))return;
   key(46);h.phase++;return;
  case 7:{
   if(!guard(copied(),"Ctrl+C rendered rich document"))return;
   const r=a.preciseEditor.positionToRectangle(firstPlain.indexOf("visible")+3);
   if(click(a.source,r.x,r.y+r.height/2))h.phase++;return;
  }
  case 8:
   if(!guard(h.links===1&&h.linkValue==="https://example.invalid/hidden-target","ordinary click activates original link once, not drag"))return;
   feed.messages=[{direction:"incoming",body:"**Supported** inline."},{direction:"incoming",body:"## Complex heading\n\n- item\n- second"}];h.waitUntil=h.ticks+5;h.phase++;return;
  case 9:
   if(!guard(!scope.active&&!scope.selectedText.length&&scope.admitted().length===0,"complex visible row refuses cross-scope partial copy"))return;
   feed.messageTextFormat=Text.RichText;
   feed.messages=[{direction:"incoming",body:"<b>Alpha</b> and <a href='https://example.invalid/html-target'>HTML link</a>."},{direction:"outgoing",body:"<i>Second HTML</i> visible."}];h.waitUntil=h.ticks+5;h.phase++;return;
  case 10:
   if(!a||!b)return;
   if(!guard(a.renderedValue==="Alpha and HTML link."&&b.renderedValue==="Second HTML visible.","HTML visible mapping"))return;
   drag(a,0,b,b.renderedValue.length);h.phase++;return;
  case 11:
   h.expected="Alpha and HTML link.\nSecond HTML visible.";
   if(!guard(scope.selectedText===h.expected&&h.links===1,"HTML drag exact visible no link"))return;
   key(46);h.phase++;return;
  case 12:
   if(!guard(copied(),"HTML Ctrl+C exact"))return;
   feed.messages=[{direction:"incoming",body:"<span style='color:red'>Unsupported style</span>"}];h.waitUntil=h.ticks+4;h.phase++;return;
  case 13:
   if(!guard(!scope.active&&!scope.selectedText.length,"unsupported HTML refused"))return;
   console.info("FINANCE_PHYSICAL_NATIVE_PASS markdown=1 html=1 wrapped=1 link_click=1 link_drag=1 clipboard=3 private=1 refused_complex=1");Qt.quit();return;
  }
 }}
}
