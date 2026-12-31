import QtQuick
import Quickshell
import "widgets/messanger"
ShellRoot {
 id:h
 property int phase:0
 property int ticks:0
 property var startRect:null
 property int dx:-88
 property int dy:36
 MessagingW{id:social;screen:Quickshell.screens[0]}
 Component.onCompleted:social.menuOpen=true
 function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children||[]){const a=find(c,n);if(a)return a;}return null;}
 function check(ok,why){if(!ok){console.error("SOCIAL_NATIVE_TITLE_FAIL",phase,why);Qt.callLater(()=>Qt.exit(1));}return ok;}
 Timer{interval:250;repeat:true;running:true;onTriggered:{
    if(++h.ticks>240){h.check(false,"timeout: "+JSON.stringify({ready:social.socialReady,position:social.sharedPositionReady,menu:social.menuOpen,index:social.activeAppIndex}));return;}
    const window=social.nativeSocialSurface,grip=h.find(window.contentItem,"socialPositionDrag");
    if(h.phase===0){
      if(!social.menuOpen||!social.socialReady||!social.sharedPositionReady||!grip?.visible||!grip.enabled||grip.width<32)return;
      if(!h.check(!social.externalSelected&&social.nativeChatSelected&&typeof window.contentItem.Window.window.startSystemMove==="function","actual local social floating surface with native seat move"))return;
      const p=grip.mapToItem(window.contentItem,grip.width/2,grip.height/2);
      h.startRect=[social.sharedPanelX,social.sharedPanelY,social.sharedPanelWidth,social.sharedPanelHeight];
      const x=Math.round(social.sharedPanelX+p.x),y=Math.round(social.sharedPanelY+p.y);
      if(x+h.dx<0)h.dx=88;if(y+h.dy>=1079)h.dy=-36;
      console.info("SOCIAL_TITLE_POINTER_READY",JSON.stringify({x:x,y:y,endX:x+h.dx,endY:y+h.dy}));
      h.phase++;return;
    }
    if(h.phase===1){
      const a=h.startRect,b=[social.sharedPanelX,social.sharedPanelY,social.sharedPanelWidth,social.sharedPanelHeight];
      if(Math.abs(b[0]-(a[0]+h.dx))>2||Math.abs(b[1]-(a[1]+h.dy))>2)return;
      if(!h.check(b[2]===a[2]&&b[3]===a[3]&&social.nativeChatSelected&&!social.externalSelected,"actual owner observed independent native move without resize or route change"))return;
      console.info("SOCIAL_TITLE_RESULT",JSON.stringify({before:a,after:b,delta:[h.dx,h.dy]}));
      console.info("SOCIAL_NATIVE_TITLE_PASS");h.phase++;h.ticks=0;return;
    }
    if(h.phase===2&&h.ticks>12)Qt.quit();
 }}
}
