import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "modules"
import "widgets"

ShellRoot {
    id:h
    property int step:0
    property int ticks:0
    property bool waiting:false
    property real compactCell:0
    property var configurations:[{w:76,h:280,name:"compact"},{w:76,h:360,name:"tall"},{w:140,h:360,name:"wide"},{w:76,h:220,name:"compact-short"},{w:40,h:160,name:"overflow"}]
    property int index:0
    TestEvent{id:pointer}
    PanelWindow {
        screen:Quickshell.screens[0];anchors{bottom:true;right:true}
        implicitWidth:70;implicitHeight:70;color:"transparent"
        SoulDock{id:dock;menuOpen:window.menuOpen;onToggleRequested:window.toggle()}
    }
    SoulW{id:window;screen:Quickshell.screens[0]}
    function find(item,name){if(!item)return null;if(item.objectName===name)return item;for(const c of item.children||[]){const m=find(c,name);if(m)return m;}return null;}
    function get(name){return find(window.contentItem,name);}
    function require(ok,label){if(!ok){console.error("SOUL_PANE_ONE_REFLOW_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
    function click(item,x,y){return item&&item.visible&&pointer.mouseClick(item,x??item.width/2,y??item.height/2,Qt.LeftButton,Qt.NoModifier,0);}
    function names(){const a=["soulPaneOneButton"];for(const n of [2,3,4])for(let i=1;i<=(n===3?5:n===4?9:8);i++)a.push("soulPaneOneSection_"+n+"_button_"+i);return a.concat(["soulPixelBrushButton","soulPaneOneSquareButton_1","soulPaneOneSquareButton_2"]);}
    function visibleBoxes(){return names().map(n=>get(n)).filter(b=>b&&b.visible);}
    function complete(v,b){const p=b.mapToItem(v,0,0);return b.width>=(b.objectName.startsWith("soulPaneOneSquare")?12:16)&&b.height===b.width&&p.x>=-.1&&p.y>=-.1&&p.x+b.width<=v.width+.1&&p.y+b.height<=v.height+.1;}
    function capture(item,name,next){
        h.waiting=true;item.grabToImage(img=>{
            const dir=Quickshell.env("PA_MANIFEST_OUT");
            if(dir&&!h.require(img.saveToFile(dir+"/soul-tools-reflow-"+name+".png"),"actual "+name+" capture"))return;
            h.waiting=false;h.step=next;
        });
    }
    Timer{
        interval:250;repeat:true;running:true
        onTriggered:{
            if(++h.ticks>100){h.require(false,"timeout "+h.step);return;}
            if(h.waiting||!dock.buttonItem.alternateArtworkReady)return;
            if(h.step===0){if(h.click(dock.buttonItem))h.step++;return;}
            const d=window.layoutDraft,b=h.get("soulPaneOneContents"),v=h.get("soulPaneOneBodyViewport"),bar=h.get("soulPaneOneBodyScrollbar");
            if(!b||!v)return;
            if(h.step===1){
                const c=h.configurations[h.index];
                d.setExtent("left-outer",c.w);d.setPaneExtent(1,c.h);h.step++;return;
            }
            if(h.step===2){
                const c=h.configurations[h.index],boxes=h.visibleBoxes(),sum=b.layoutPlan.heights.reduce((a,k)=>a+k,0);
                if(!h.require(Math.abs(sum-v.contentHeight)<.1&&b.layoutPlan.heights[0]<=32&&boxes.every(x=>h.complete(v,x)),"exact section height and complete visible boxes "+c.name+" "+[sum,v.contentHeight,b.layoutPlan.heights[0],boxes.length]))return;
                for(let i=1;i<=4;i++){
                    const div=h.get("soulPaneOneDivider_"+i),group=h.get("soulPaneOneSection_"+i);
                    if(!h.require(Math.abs(div.y+div.height/2-group.y-group.height)<.1,"divider follows section "+i))return;
                }
                if(c.name!=="overflow"&&c.name!=="compact-short"){
                    const final=h.get("soulPaneOneSection_5"),clear=h.get("soulPaneOneTransparentInk"),camera=h.get("soulPaneOneSection_4_button_9"),operation=h.get("soulPaneOneSection_4_button_1"),figure=h.get("soulPaneOneSection_4_button_2"),shape=h.get("soulPaneOneSection_3_button_5");if(!h.require(operation.mapToItem(camera,0,0).y< -1&&camera.mapToItem(shape,0,0).y< -1,"Operation then Camera lead middle rail "+c.name))return;
                    if(!h.require(!b.needsScroll&&boxes.length===26&&(!bar||!bar.scrollable)&&Math.abs(final.y+final.height-v.height)<.1&&clear&&clear.visible,"fit-first all 26 and footer at bottom "+c.name+" details "+JSON.stringify({scroll:b.needsScroll,boxes:boxes.length,bar:bar?.scrollable,final:final.y+final.height,vh:v.height,clear:clear?.visible,groups:b.layoutPlan.groups,missing:names().filter(n=>!get(n)?.visible)})))return;
                    const bottom=clear.mapToItem(v,0,clear.height).y;
                    if(!h.require(v.height-bottom<=12&&v.height-bottom>=0,"transparent cap follows bottom "+c.name+" "+[v.height,bottom]))return;
                    if(c.name==="compact")h.compactCell=b.layoutPlan.groups[1].cell;
                    else if(!h.require(b.layoutPlan.groups[1].cell>=h.compactCell&&b.layoutPlan.groups[1].cell<=22,"larger pane fits equal or larger actual tools "+c.name))return;
                    h.capture(b,c.name,3);return;
                }
                if(!h.require(b.needsScroll&&b.showGutter&&bar.scrollable&&boxes.length>0&&boxes.length<26,"genuine overflow only"))return;
                if(!h.require(h.click(bar,bar.width/2,bar.height-1),"actual overflow star pointer"))return;
                h.step=4;return;
            }
            if(h.step===3){h.index++;h.step=1;return;}
            if(h.step===4){
                const boxes=h.visibleBoxes(),secondary=h.get("soulPaneOneSquareButton_2");
                if(!h.require(v.contentY>0&&secondary.visible&&boxes.every(x=>h.complete(v,x))&&h.click(secondary,secondary.width-2,secondary.height-2),"actual bottom scroll and secondary ink pointer"))return;
                h.step++;return;
            }
            if(h.step===5){
                if(!h.require(d.colorDraft.activeSlot==="secondary","actual retained swatch selection"))return;
                const c=h.configurations[h.index];h.capture(b,c.name,c.name==="compact-short"?3:6);return;
            }
            if(h.step===6){
                console.info("SOUL_PANE_ONE_REFLOW_NATIVE_PASS compact=26 tall=26 wide=26 short_overflow=1 bottom=1 sections=1 divider=1 overflow=1 pointer=1");Qt.quit();
            }
        }
    }
}
