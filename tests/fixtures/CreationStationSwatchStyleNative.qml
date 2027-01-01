import QtQuick
import QtTest
import Quickshell
import "widgets"
import "components" as C

ShellRoot {
    id:h
    TestEvent {id:pointer}
    Window {
        visible:true;width:1340;height:900
        CreationStationSurface {id:surface;x:30;y:60;width:1120;height:650;menuOpen:true}
    }
    property int step:0
    property int ticks:0
    property bool capturing:false
    property var expected:({})
    function find(item,name){if(!item)return null;if(item.objectName===name)return item;for(const c of item.children||[]){const r=find(c,name);if(r)return r;}return null;}
    function item(name){return find(surface,name);}
    function check(ok,label){if(!ok){console.error("SWATCH_STYLE_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
    function click(name){const v=item(name);return !!v&&pointer.mouseClick(v,v.width/2,v.height/2,Qt.LeftButton,Qt.NoModifier,0);}
    function move(name){const v=item(name);if(!v)return false;pointer.mouseMove(v,v.width/2,v.height/2,20,Qt.NoButton,Qt.NoModifier);return true;}
    function same(a,b){return Qt.colorEqual(a,b);}
    function capture(name,obj){
        capturing=true;
        if(!obj.grabToImage(result=>{
            if(!h.check(result.saveToFile(Quickshell.env("PA_SWATCH_STYLE_OUT")+"/"+name+".png"),"native capture "+name))return;
            h.capturing=false;h.step++;
        }))check(false,"grab "+name);
    }
    function role(name){return item("creationStationSwatch_"+name);}
    function art(name){return item("creationStationSwatchArt_"+name);}
    Timer {
        repeat:true;running:true;interval:180
        onTriggered:{
            if(++h.ticks>140){h.check(false,"timeout "+h.step);return;}
            if(h.capturing)return;
            const d=surface.paletteDraftLoader.item,w=h.item("creationStationColorWheel");
            switch(h.step){
            case 0:
                if(!d||!w)return;
                if(!h.check(h.click("creationStationSwatch_orange")&&h.move("creationStationPaletteHex"),"actual Palette selection"))return;
                h.step++;return;
            case 1:
                if(!h.check(["dark","black","white","yellow","cyan"].every(id=>!!h.role(id)&&h.same(h.role(id).idleBorderColor,d.colorFor(id))&&h.same(h.role(id).activeBorderColor,d.colorFor(id))&&h.same(h.art(id).ink,d.colorFor(id))),"idle actual color rims and sampled star ink"))return;
                if(!h.check(h.role("dark").width===h.role("white").width&&h.role("dark").height===h.role("white").height&&h.art("dark").contrastNeeded&&h.same(h.role("dark").fillColor,"#C7D0D2"),"dark full-footprint contrast backing"))return;
                console.info("SWATCH_RIM_DARK",String(d.colorFor("dark")));console.info("SWATCH_RIM_WHITE",String(d.colorFor("white")));console.info("SWATCH_RIM_CYAN",String(d.colorFor("cyan")));console.info("SWATCH_RIM_YELLOW",String(d.colorFor("yellow")));
                h.capture("dark",h.role("dark"));return;
            case 2:h.capture("white",h.role("white"));return;
            case 3:h.capture("cyan",h.role("cyan"));return;
            case 4:
                if(!h.check(h.move("creationStationSwatch_yellow"),"actual yellow hover pointer"))return;
                h.step++;return;
            case 5:
                if(!h.check(h.role("yellow").hovered&&h.same(h.role("yellow").activeBorderColor,C.Colors.orange)&&h.same(h.art("yellow").ink,d.colorFor("yellow"))&&h.same(h.role("yellow").fillColor,h.role("yellow").idleFillColor),"yellow hover preserves orange semantic rim; fallback full backing keeps yellow visible"))return;
                h.capture("yellow-hover",h.role("yellow"));return;
            case 6:
                if(!h.check(h.click("creationStationSwatch_yellow"),"actual yellow select"))return;h.step++;return;
            case 7:
                if(!h.check(d.selectedRole==="yellow"&&h.same(h.role("yellow").activeBorderColor,C.Colors.yellow)&&h.same(h.role("yellow").fillColor,C.Colors.magenta)&&h.same(h.art("yellow").ink,d.selectedColor)&&h.same(h.item("creationStationSelectedSwatchArt").ink,d.selectedColor)&&h.same(w.draft.selectedColor,d.selectedColor),"yellow selection uses full magenta face/yellow rim; wheel and actual sample consistent"))return;
                h.capture("yellow-selected",h.role("yellow"));return;
            case 8:
                if(!h.check(h.click("creationStationMode_actions"),"Machine pointer"))return;h.step++;return;
            case 9:
                if(!h.check(h.click("creationStationMachineMode_telemetry"),"Telemetry pointer"))return;h.step++;return;
            case 10:
                if(!h.check(h.item("creationStationTelemetrySwatch_0")&&h.same(h.item("creationStationTelemetrySwatch_0").idleBorderColor,C.Colors.cyan)&&h.click("creationStationTelemetrySwatch_0"),"actual Telemetry swatch same shared style"))return;
                if(!h.check(surface.telemetryDraftLoader.item.style.trace.toLowerCase()===String(C.Colors.cyan).toLowerCase(),"native swatch selection actual trace"))return;
                console.info("SWATCH_STYLE_NATIVE_PASS actual_rim=1 dark=1 hover=1 selected=1 wheel=1 pointer=1");Qt.quit();return;
            }
        }
    }
}
