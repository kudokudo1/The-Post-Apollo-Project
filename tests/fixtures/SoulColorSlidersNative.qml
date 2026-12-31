import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "modules"
import "widgets"
import "components"
ShellRoot {
    id:h
    property int step:0
    property int ticks:0
    property int index:0
    property bool waiting:false
    property var keys:["h","s","v","r","g","b"]
    property string primaryBefore:""
    property string secondaryBefore:""
    property string retained:""
    property string sourceBefore:""
    TestEvent{id:pointer}
    PanelWindow {
        screen:Quickshell.screens[0];anchors{bottom:true;right:true}
        implicitWidth:70;implicitHeight:70;color:"transparent"
        SoulDock{id:dock;menuOpen:window.menuOpen;onToggleRequested:window.toggle()}
    }
    SoulW{id:window;screen:Quickshell.screens[0]}
    function find(item,name){if(!item)return null;if(item.objectName===name)return item;for(const c of item.children||[]){const m=find(c,name);if(m)return m;}return null;}
    function get(name){return find(window.contentItem,name);}
    function require(ok,label){if(!ok){console.error("SOUL_COLOR_SLIDERS_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
    function click(item,x,y){return item&&item.visible&&pointer.mouseClick(item,x??item.width/2,y??item.height/2,Qt.LeftButton,Qt.NoModifier,0);}
    function source(){const a=window.artboardDraft;return JSON.stringify([String(Colors.red),String(Colors.white),a.boards,a.selectedId]);}
    function capture(item,name,next) {
        h.waiting=true;
        item.grabToImage(img=>{
            const dir=Quickshell.env("PA_MANIFEST_OUT");
            if(dir&&!h.require(img.saveToFile(dir+"/"+name+".png"),"native preview "+name))return;
            h.waiting=false;h.step=next;
        });
    }
    Timer{
        interval:250;repeat:true;running:true
        onTriggered:{
            if(++h.ticks>140){h.require(false,"timeout "+h.step);return;}
            if(h.waiting||!dock.buttonItem.alternateArtworkReady)return;
            if(h.step===0){if(h.click(dock.buttonItem))h.step++;return;}
            const d=window.layoutDraft,c=d.colorDraft,p=h.get("soulPane3ColorSliders"),w=h.get("soulPane3SliderWorkspace");
            if(h.step===1){
                h.sourceBefore=h.source();h.primaryBefore=c.slotHex("primary");h.secondaryBefore=c.slotHex("secondary");
                d.setExtent("left-inner",170);d.setPaneExtent(3,320);
                h.step=101;return;
            }
            if(h.step===101){if(h.click(h.get("soulPane3Mode_2")))h.step=2;return;}
            if(h.step===2){
                if(!h.require(p&&w&&c.activeSlot==="primary"&&h.get("soulPane3SelectedHex").text===c.selectedHex,"Mode2 owns same initial color "+[!!p,!!w,c.activeSlot,c.selectedHex,h.get("soulPane3SelectedHex")?.text,d.paneMode(3)]))return;
                h.step++;return;
            }
            if(h.step===3){
                const slider=h.get("soulPane3Slider_"+h.keys[h.index]);
                if(!h.require(slider&&slider.width>=15,"real shared rail "+h.keys[h.index]))return;
                if(h.keys[h.index]!=="h"){const y=slider.mapToItem(w.contentItem,0,0).y;w.contentY=Math.max(0,Math.min(w.contentHeight-w.height,y-w.height/2));}
                h.step++;return;
            }
            if(h.step===4){
                const slider=h.get("soulPane3Slider_"+h.keys[h.index]);const old=slider.currentValue;
                const f=old>slider.maximumValue*.5?.2:.8;
                h.retained=String(old);
                if(!h.require(h.keys[h.index]==="h"?h.click(slider,slider.width/2,slider.height*(1-f)):h.click(slider,slider.width*f,slider.height/2),"actual pointer "+h.keys[h.index]))return;
                h.step++;return;
            }
            if(h.step===5){
                const slider=h.get("soulPane3Slider_"+h.keys[h.index]);
                if(!h.require(Math.abs(slider.currentValue-Number(h.retained))>=1&&h.get("soulPane3SliderValue_"+h.keys[h.index]).text===String(slider.currentValue)
                    &&c.activeSlot==="primary"&&c.slotHex("secondary")===h.secondaryBefore&&h.source()===h.sourceBefore,"shared channel readback "+h.keys[h.index]))return;
                h.index++;h.step=h.index<h.keys.length?3:6;return;
            }
            if(h.step===6){
                h.primaryBefore=c.slotHex("primary");
                h.capture(p,"soul-color-sliders-wide",106);return;
            }
            if(h.step===106){
                // The new canonical diagonal chips overlap. The back chip
                // is selected by the exposed lower-right corner, not the
                // centre covered by the current front chip.
                const secondary=h.get("soulPaneThreeSquareButton_2");
                if(!h.require(secondary&&h.click(secondary,secondary.width-2,secondary.height-2),"actual exposed secondary selection"))return;
                h.step=7;return;
            }
            if(h.step===7){
                if(!h.require(c.activeSlot==="secondary","actual secondary chip owns front slot"))return;
                w.contentY=0;h.step=107;return;
            }
            if(h.step===107){
                const slider=h.get("soulPane3Slider_v");
                if(!h.require(c.activeSlot==="secondary"&&h.click(slider,slider.width*.75,slider.height/2),"secondary brightness pointer"))return;
                h.step=8;return;
            }
            if(h.step===8){
                if(!h.require(c.slotHex("primary")===h.primaryBefore&&c.slotHex("secondary")!==h.secondaryBefore,"independent second ink"))return;
                if(!h.require(h.click(h.get("soulPaneThreeTransparentInk")),"actual transparent selection"))return;
                h.step++;return;
            }
            if(h.step===9){
                if(!h.require(c.selectedAlpha===0&&c.activeSlot==="transparent"&&h.get("soulPane3SelectedHex").text==="TRANSPARENT","transparent retained front, no fake alpha"))return;
                const slider=h.get("soulPane3Slider_v");
                if(!h.require(h.click(slider,slider.width*.3,slider.height/2),"transparent resumes retained secondary on edit"))return;
                h.step++;return;
            }
            if(h.step===10){
                if(!h.require(c.activeSlot==="secondary"&&c.selectedAlpha===255&&c.slotHex("primary")===h.primaryBefore,"edit resumes only retained secondary"))return;
                h.retained=c.selectedHex;
                if(!h.require(h.click(h.get("soulPane3Mode_1")),"actual wheel mode"))return;
                h.step++;return;
            }
            if(h.step===11){
                if(!h.require(h.get("soulPane3HsvWheel")&&c.selectedHex===h.retained&&h.get("soulPane3SelectedHex").text===h.retained,"wheel reflects same color"))return;
                if(!h.require(h.click(h.get("soulPane3Mode_2")),"return Mode2"))return;
                h.step++;return;
            }
            if(h.step===12){
                if(!h.require(p&&h.get("soulPane3SelectedHex").text===h.retained&&h.source()===h.sourceBefore,"same color after remount"))return;
                d.setExtent("left-inner",48);d.setPaneExtent(3,170);h.step++;return;
            }
            if(h.step===13){
                const rail=h.get("soulPane3SliderScrollbar");
                if(!h.require(p&&rail&&rail.visible&&w.contentHeight>w.height&&w.width+rail.reservedExtent<=p.width,"compact reserved gutter"))return;
                w.contentY=w.contentHeight-w.height;h.step++;return;
            }
            if(h.step===14){
                const last=h.get("soulPane3Slider_b");
                if(!h.require(last&&last.width>=10&&h.click(last,last.width*.7,last.height/2),"compact last slider reachable"))return;
                h.step++;return;
            }
            if(h.step===15){
                if(!h.require(c.activeSlot==="secondary"&&c.slotHex("primary")===h.primaryBefore&&h.source()===h.sourceBefore,"compact still independent"))return;
                h.capture(p,"soul-color-sliders-compact",16);return;
            }
            if(h.step===16){
                console.info("SOUL_COLOR_SLIDERS_NATIVE_PASS six=1 primary=1 secondary=1 transparent=1 wheel=1 compact=1 isolated=1");Qt.quit();
            }
        }
    }
}
