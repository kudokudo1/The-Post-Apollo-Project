import QtQuick
import QtTest
import Quickshell
import "widgets"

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
    property real pausedAt:0
    property var savedRecipe:null
    property string palette:""
    property string geometry:""
    function find(item,name){
        if(!item)return null;
        if(item.objectName===name)return item;
        for(const child of item.children||[]){const value=find(child,name);if(value)return value;}
        return null;
    }
    function item(name){return find(surface,name);}
    function check(ok,label){if(!ok){console.error("TELEMETRY_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
    function click(name,fraction=.5){
        const v=item(name);return !!v&&pointer.mouseClick(v,v.width*fraction,v.height/2,Qt.LeftButton,Qt.NoModifier,0);
    }
    function capture(name){
        const stage=item("creationStationTelemetryStage");capturing=true;
        if(!stage.grabToImage(result=>{
            if(!h.check(result.saveToFile(Quickshell.env("PA_TELE_OUT")+"/"+name+".png"),"save "+name))return;
            h.capturing=false;h.step++;
        }))check(false,"grab "+name);
    }
    function geo(){return JSON.stringify([surface.x,surface.y,surface.width,surface.height]);}
    function pal(){return JSON.stringify(surface.paletteDraftLoader.item.document);}
    Timer {
        repeat:true;running:true;interval:170
        onTriggered:{
            if(++h.ticks>140){h.check(false,"timeout "+h.step);return;}
            if(h.capturing)return;
            const d=surface.telemetryDraftLoader.item,graph=h.item("creationStationTelemetryGraph");
            switch(h.step){
            case 0:h.palette=h.pal();h.geometry=h.geo();if(!h.check(!d&&h.click("creationStationMode_actions"),"Machine pointer; lazy draft"))return;h.step++;return;
            case 1:if(!h.check(h.click("creationStationMachineMode_telemetry"),"Telemetry pointer"))return;h.step++;return;
            case 2:if(!h.check(d&&graph&&graph.historyValues.length===48&&graph.graphPoints.length===48&&graph.traceLineWidth===2&&graph.gridLineCount===3,"actual native graph default"))return;h.capture("start");return;
            case 3:
                if(!h.check(h.click("creationStationTelemetryMetric_io")&&h.click("creationStationTelemetryInk_trace")&&h.click("creationStationTelemetrySwatch_0"),"actual metric and trace ink pointer"))return;h.step++;return;
            case 4:
                if(!h.check(d.metric==="io"&&graph.accent.toString()===d.style.trace.toLowerCase()&&h.click("creationStationTelemetryParameter_fillOpacity",.82)&&h.click("creationStationTelemetryShape_point"),"actual fill and native shape pointer"))return;h.step++;return;
            case 5:
                if(!h.check(graph.traceFillOpacity>.6&&graph.traceFillShape==="point"&&h.click("creationStationTelemetryParameter_gridLines",.7)&&h.click("creationStationTelemetryParameter_lineWidth",.8),"actual grid and trace width controls"))return;h.step++;return;
            case 6:
                if(!h.check(graph.gridLineCount>=5&&graph.traceLineWidth>=3&&h.click("creationStationTelemetryParameter_slots",.7)&&h.click("creationStationTelemetryParameter_range",.7),"actual slots and minimum range"))return;h.step++;return;
            case 7:
                if(!h.check(graph.historyValues.length===d.style.slots&&graph.graphPoints.length===d.style.slots&&graph.graphRange===d.style.range&&h.click("creationStationTelemetryNext"),"real bounded geometry sample and Next"))return;
                h.savedRecipe=JSON.stringify(d.style);h.capture("scrub");return;
            case 8:surface.width=320;surface.height=280;h.step++;return;
            case 9:{
                const work=h.item("creationStationTelemetryWorkspace"),v=h.item("creationStationTelemetryVerticalScrollbar"),x=h.item("creationStationTelemetryHorizontalScrollbar");
                if(!h.check(work.contentWidth>=730&&work.contentHeight>=342&&v.visible&&x.visible,"compact workspace both reserved scroll gutters"))return;
                if(!h.check(pointer.mouseClick(v,v.width/2,v.height-3,Qt.LeftButton,Qt.NoModifier,0)&&pointer.mouseClick(x,x.width-3,x.height/2,Qt.LeftButton,Qt.NoModifier,0),"actual both compact scrollbar pointers"))return;
                h.step++;return;
            }
            case 10:
                if(!h.check(h.item("creationStationTelemetryWorkspace").contentX>0&&h.item("creationStationTelemetryWorkspace").contentY>0,"both rails move viewport"))return;surface.width=1120;surface.height=650;h.step++;return;
            case 11:if(!h.check(h.click("creationStationMachineMode_universal"),"leave Telemetry"))return;h.step++;return;
            case 12:
                if(!h.check(!h.item("creationStationTelemetryGraph")&&JSON.stringify(d.style)===h.savedRecipe&&h.click("creationStationMachineMode_telemetry"),"closed preview retires and style retained"))return;h.step++;return;
            case 13:
                if(!h.check(h.item("creationStationTelemetryGraph")&&JSON.stringify(d.style)===h.savedRecipe&&h.geo()===h.geometry&&h.pal()===h.palette,"no live palette or geometry write"))return;
                console.info("TELEMETRY_NATIVE_PASS actual_graph=1 styles=1 samples=1 compact=1 isolation=1");Qt.quit();return;
            }
        }
    }
}
