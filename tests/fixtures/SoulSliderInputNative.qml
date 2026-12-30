import QtQuick
import QtTest
import Quickshell
import "widgets"
import "components"
ShellRoot{
    id:h
    property int step:0
    property int ticks:0
    property var old:null
    property string other:""
    property real scrollBefore:0
    property bool waiting:false
    SoulColorDraft{id:ink}
    TestCase{id:keys;when:false}
    Window{
        id:window;visible:true;width:320;height:390;color:"#17111e"
        SoulPaneThreeColorSliders{id:panel;x:20;y:20;width:170;height:310;draft:ink;TestEvent{id:p}}
    }
    function find(item,n){if(item.objectName===n)return item;for(const c of item.children||[]){const q=find(c,n);if(q)return q;}return null;}
    function get(n){return find(panel,n);}
    function check(ok,label){if(!ok){console.error("SOUL_SLIDER_INPUT_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
    function hsv(){return [ink.hue,ink.saturation,ink.brightness];}
    function rgb(){return ["r","g","b"].map(k=>panel.channelValue(k));}
    function same(a,b){return JSON.stringify(a)===JSON.stringify(b);}
    function wheel(item,delta){p.mouseMove(item,item.width/2,item.height/2,15,Qt.NoButton,Qt.NoModifier);return p.mouseWheel(item,item.width/2,item.height/2,Qt.NoButton,Qt.NoModifier,0,delta,0);}
    function readout(k){return get("soulPane3SliderValue_"+k);}
    function field(k){return get("soulPane3SliderInput_"+k);}
    function click(item){return item&&item.visible&&p.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,0);}
    function reveal(item){const f=get("soulPane3SliderWorkspace"),y=item.mapToItem(f.contentItem,0,0).y;f.contentY=Math.max(0,Math.min(f.contentHeight-f.height,y-f.height/2));}
    function typeDigits(value){for(const c of String(value))keys.keyClick(Qt.Key_0+Number(c),Qt.NoModifier,0);}
    Timer{interval:170;repeat:true;running:true;onTriggered:{
        if(h.waiting)return;
        if(++h.ticks>100){h.check(false,"timeout "+h.step);return;}
        const f=h.get("soulPane3SliderWorkspace");
        if(h.step===0){window.requestActivate();ink.editHsv(.25,.60,.70);h.other=ink.slotHex("secondary");h.step++;return;}
        if(h.step===1){h.old=h.hsv();h.scrollBefore=f.contentY;h.wheel(h.get("soulPane3Slider_h"),120);h.step++;return;}
        if(h.step===2){
            if(!h.check(Math.abs(ink.hue-h.old[0]-1/360)<1e-9&&ink.saturation===h.old[1]&&ink.brightness===h.old[2]&&f.contentY===h.scrollBefore,"one Hue wheel exact one detent, S/V and parent unchanged "+JSON.stringify(h.hsv())))return;
            h.old=h.hsv();h.wheel(h.get("soulPane3SliderLabel_s"),120);h.step++;return;
        }
        if(h.step===3){
            if(!h.check(ink.hue===h.old[0]&&Math.abs(ink.saturation-h.old[1]-.01)<1e-9&&ink.brightness===h.old[2],"hover label changes only Saturation"))return;
            h.old=h.hsv();h.wheel(h.readout("v"),-120);h.step++;return;
        }
        if(h.step===4){
            if(!h.check(ink.hue===h.old[0]&&ink.saturation===h.old[1]&&Math.abs(ink.brightness-h.old[2]+.01)<1e-9,"hover readout changes only Brightness"))return;
            h.old=h.rgb();h.wheel(h.get("soulPane3Slider_r"),120);h.step++;return;
        }
        if(h.step===5){
            const q=h.rgb();if(!h.check(q[0]===h.old[0]+1&&q[1]===h.old[1]&&q[2]===h.old[2],"one RGB red wheel, Green/Blue unchanged"))return;
            h.old=h.hsv();if(!h.check(h.click(h.readout("h")),"actual clickable numeric readout"))return;h.step++;return;
        }
        if(h.step===6){
            const i=h.field("h");if(!h.check(i&&i.activeFocus&&i.selectedText===i.text,"actual native editor focuses/selects existing digits"))return;
            h.typeDigits(125);
            if(!h.check(i.text==="125"&&h.same(h.hsv(),h.old),"digits edit draft only, no live color before Enter"))return;
            h.waiting=true;panel.grabToImage(img=>{
                const dir=Quickshell.env("PA_MANIFEST_OUT");
                if(dir&&!h.check(img.saveToFile(dir+"/soul-slider-inline-number.png"),"actual inline number screenshot"))return;
                h.waiting=false;h.step=106;
            });return;
        }
        if(h.step===106){
            keys.keyClick(Qt.Key_Return,Qt.NoModifier,0);h.step=7;return;
        }
        if(h.step===7){
            if(!h.check(!h.field("h")&&Math.abs(ink.hue-125/360)<1e-9&&ink.saturation===h.old[1]&&ink.brightness===h.old[2],"Enter commits only Hue exact value"))return;
            h.old=h.hsv();if(!h.check(h.click(h.readout("s")),"actual Saturation edit"))return;h.step++;return;
        }
        if(h.step===8){
            h.typeDigits(999);keys.keyClick(Qt.Key_Escape,Qt.NoModifier,0);h.step++;return;
        }
        if(h.step===9){
            if(!h.check(!h.field("s")&&h.same(h.hsv(),h.old),"Escape discards edited digits"))return;
            if(!h.check(h.click(h.readout("s")),"actual repeat edit"))return;h.step++;return;
        }
        if(h.step===10){h.typeDigits(999);keys.keyClick(Qt.Key_Return,Qt.NoModifier,0);h.step++;return;}
        if(h.step===11){
            if(!h.check(ink.saturation===1&&ink.hue===h.old[0]&&ink.brightness===h.old[2],"overrange Enter clamps only Saturation"))return;
            h.old=h.rgb();if(!h.check(h.click(h.readout("b")),"actual RGB blue numeric editor"))return;h.step++;return;
        }
        if(h.step===12){h.typeDigits(12);keys.keyClick(Qt.Key_Return,Qt.NoModifier,0);h.step++;return;}
        if(h.step===13){
            const q=h.rgb();if(!h.check(q[0]===h.old[0]&&q[1]===h.old[1]&&q[2]===12,"RGB numeric only Blue; HSV derives linked values"))return;
            h.old=h.hsv();if(!h.check(h.click(h.readout("v")),"open front-slot text edit"))return;h.step++;return;
        }
        if(h.step===14){h.typeDigits(45);ink.selectSlot("secondary");h.step++;return;}
        if(h.step===15){
            if(!h.check(!h.field("v")&&ink.slotHex("secondary")===h.other,"slot switch cancels prior input, no overwrite"))return;
            ink.selectSlot("primary");if(!h.check(h.same(h.hsv(),h.old),"previous primary unchanged after canceled edit"))return;
            panel.width=48;panel.height=170;h.step++;return;
        }
        if(h.step===16){h.reveal(h.get("soulPane3SliderRow_b"));h.step++;return;}
        if(h.step===17){h.old=h.rgb();h.scrollBefore=f.contentY;h.wheel(h.get("soulPane3Slider_b"),120);h.step++;return;}
        if(h.step===18){
            const q=h.rgb();if(!h.check(q[0]===h.old[0]&&q[1]===h.old[1]&&q[2]===h.old[2]+1&&f.contentY===h.scrollBefore,"compact last channel wheel owns row and no parent scroll"))return;
            if(!h.check(h.click(h.readout("b")),"compact numeric actual pointer"))return;h.step++;return;
        }
        if(h.step===19){h.typeDigits(300);keys.keyClick(Qt.Key_Return,Qt.NoModifier,0);h.step++;return;}
        if(h.step===20){
            const q=h.rgb();if(!h.check(q[0]===h.old[0]&&q[1]===h.old[1]&&q[2]===255&&ink.slotHex("secondary")===h.other,"compact numeric clamp and independent other swatch"))return;
            console.info("SOUL_SLIDER_INPUT_NATIVE_PASS hover=4 row_label=1 row_value=1 one_detent=1 native_number=1 clamp=2 escape=1 slots=1 compact=1");Qt.quit();
        }
    }}
}
