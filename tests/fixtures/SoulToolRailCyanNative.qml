import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "widgets"
import "components"
ShellRoot{
 id:h;property int step:0;property int ticks:0;property int index:0;property bool busy:false
 readonly property var tools:[
    {name:"pen",object:"soulPaneOneSection_2_button_1",id:"1:0"},
    {name:"pencil",object:"soulPaneOneSection_2_button_2",id:"1:1"},
    {name:"eraser",object:"soulPaneOneSection_2_button_4",id:"1:3"},
    {name:"line",object:"soulPaneOneSection_4_button_2",id:"3:1"},
    {name:"text",object:"soulPaneOneSection_4_button_3",id:"3:2"},
    {name:"magick-fx",object:"soulPaneOneSection_2_button_6",id:"1:5"},
    {name:"magick-wand",object:"soulPaneOneSection_3_button_2",id:"2:1"},
    {name:"operation",object:"soulPaneOneSection_4_button_1",id:"3:0"},
    {name:"camera",object:"soulPaneOneSection_4_button_9",id:"3:8"}
 ]
 TestEvent{id:pointer}
 SoulW{id:w;screen:Quickshell.screens[0];menuOpen:true;WlrLayershell.keyboardFocus:WlrKeyboardFocus.Exclusive}
 function find(item,name){if(!item)return null;if(item.objectName===name)return item;for(const c of item.children||[]){const q=find(c,name);if(q)return q;}return null;}
 function get(name){return find(w.contentItem,name)}
 function check(ok,why){if(!ok){console.error("SOUL_PERSPECTIVE3D_FAIL cyan",step,index,why);busy=true;Qt.callLater(()=>Qt.exit(1));}return ok;}
 function same(a,b){return Qt.colorEqual(a,b)}
 function moveAway(){const v=get("soulWorkspaceViewport");pointer.mouseMove(v,v.width-10,v.height-10,10,Qt.NoButton,Qt.NoModifier);}
 function capture(item,name,next){busy=true;item.grabToImage(i=>{if(!i.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"))h.check(false,"actual capture "+name);else{busy=false;step=next;}})}
 Timer{interval:220;repeat:true;running:true;onTriggered:{
    if(busy)return;if(++ticks>170){check(false,"timeout");return;}
    const d=w.layoutDraft,a=w.artboardDraft,pane=get("soulPaneOneContents");if(!pane||!w.layoutPreferences.loaded)return;
    if(Quickshell.env("SOUL_SNAP_PHASE")==="read"){console.info("SOUL_PERSPECTIVE3D_PASS cyan read");Qt.quit();return;}
    if(step===0){d.setExtent("left-outer",76);d.setPaneExtent(1,360);if(d.paneButtonOpen(1,1))d.togglePaneButton(1,1);moveAway();step++;return;}
    if(step===1){
        if(index===0){
            const rows=JSON.stringify(pane.toolRows);
            if(!check(rows===JSON.stringify([[[0,0]],[[1,0],[1,1],[1,2],[-1,0],[1,5],[1,3],[1,4],[2,2],[2,3],[1,6]],[[3,0],[3,8],[2,4],[2,0],[2,1],[1,7]],[[3,1],[3,2],[3,3],[3,4],[3,5],[3,6],[3,7]],[[4,0],[4,1]]]),"actual reordered stable visual tool rows"))return;
        }
        const b=get(tools[index].object);if(!b)return;
        if(!check(b.visible&&!b.selected&&!b.hovered&&same(b.accentColor,Colors.cyan)&&same(b.foregroundColor,Colors.cyan)&&same(b.contentGlowColor,Colors.cyan)&&b.contentGlowSource===b.contentItem,"actual named tool idle cyan face and sampled glow "+tools[index].name))return;
        if(tools[index].name==="magick-fx"&&!check(b.Accessible.name==="Magick FX"&&find(b,"soulDrawingToolIcon_effects"),"renamed FX retains actual glyph and ID"))return;
        if(tools[index].name==="magick-wand"&&!check(b.Accessible.name==="Magick Wand"&&find(b,"soulDrawingToolIcon_wand"),"renamed Wand retains actual glyph and ID"))return;
        if(tools[index].name==="operation"&&!check(find(b,"soulOperationArtwork")?.status===Image.Ready&&String(find(b,"soulOperationArtwork").source).includes("soul-kudo-compact-tool-cyan.svg"),"exact canonical Soul artwork for Operation"))return;
        capture(b.contentItem,tools[index].name+"-idle",2);return;}
    if(step===2){index++;if(index<tools.length){step=1;return;}capture(pane,"soul-rail-cyan",3);return;}
    if(step===3){const b=get("soulPaneOneSection_4_button_1");pointer.mouseMove(b,b.width/2,b.height/2,20,Qt.NoButton,Qt.NoModifier);step++;return;}
    if(step===4){const b=get("soulPaneOneSection_4_button_1");if(!check(b.hovered&&same(b.foregroundColor,Colors.orange)&&same(b.contentGlowColor,Colors.orange)&&String(find(b,"soulOperationArtwork").source).includes("tool-orange.svg"),"actual Operation hover uses standard orange feedback"))return;capture(b.contentItem,"operation-hover",5);return;}
    if(step===5){const b=get("soulPaneOneSection_4_button_1");pointer.mousePress(b,b.width/2,b.height/2,Qt.LeftButton,Qt.NoModifier,0);if(!check(b.pressed&&same(b.foregroundColor,Colors.black),"actual canonical press ink"))return;pointer.mouseRelease(b,b.width/2,b.height/2,Qt.LeftButton,Qt.NoModifier,0);moveAway();step++;return;}
    if(step===6){const b=get("soulPaneOneSection_4_button_1");if(!check(d.paneOneActiveButton==="3:0"&&b.selected&&same(b.foregroundColor,Colors.magenta)&&same(b.contentGlowColor,Colors.magenta)&&String(find(b,"soulOperationArtwork").source).includes("tool-magenta.svg"),"actual Operation pointer selection and canonical selected ink"))return;capture(b.contentItem,"operation-selected",7);return;}
    if(step===7){const box=get("soulPaneOneSection_2_button_6");if(!check(pointer.mouseClick(box,box.width/2,box.height/2,Qt.LeftButton,Qt.NoModifier,0)&&d.paneOneActiveButton==="1:5","actual renamed Magick FX pointer"))return;const wand=get("soulPaneOneSection_3_button_2");if(!check(pointer.mouseClick(wand,wand.width/2,wand.height/2,Qt.LeftButton,Qt.NoModifier,0)&&d.paneOneActiveButton==="2:1","actual renamed Magick Wand pointer"))return;
       for(const [name,id] of [["soulPaneOneSection_2_button_8","1:7"],["soulPaneOneSection_3_button_3","2:2"],["soulPaneOneSection_3_button_4","2:3"]]){
           const tool=get(name);if(!check(pointer.mouseClick(tool,tool.width/2,tool.height/2,Qt.LeftButton,Qt.NoModifier,0)&&d.paneOneActiveButton===id,"reordered actual stable tool "+id))return;
       }
       console.info("SOUL_PERSPECTIVE3D_PASS cyan write");Qt.quit();}
 }}
}
