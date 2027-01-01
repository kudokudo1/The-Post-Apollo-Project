import QtQuick
import QtQuick.Controls as Controls
import "../../components"

// CPU CAP is read-only, selected process + birth only. The shared telemetry
// owner holds the request; this pane never starts a timer or process.
Item {
    id: pane
    objectName: "cpuplusCpuActuatorPane"
    required property var telemetry
    property var target: null
    signal clearTargetRequested()
    readonly property string demandToken: "cpuplus-cpu-detail:"+Date.now()+":"+Math.random().toString(36)
    readonly property bool targetValid: !!target && Number.isSafeInteger(target.pid) && target.pid>1
        && Number.isSafeInteger(target.startTicks) && target.startTicks>0
    readonly property var sample: visible && telemetry?.cpuDetailRequest?.token===demandToken
        ? telemetry.cpuDetailSample : null
    function settleDemand() {
        if(!telemetry)return;
        const valid=!!target&&Number.isSafeInteger(target.pid)&&target.pid>1
            &&Number.isSafeInteger(target.startTicks)&&target.startTicks>0;
        if(visible) telemetry.acquireCpuDetail(demandToken,valid?target.pid:0,valid?target.startTicks:0);
        else telemetry.releaseCpuDetail(demandToken);
    }
    onVisibleChanged: settleDemand()
    onTargetChanged: settleDemand()
    Component.onCompleted: settleDemand()
    Component.onDestruction: if(telemetry)telemetry.releaseCpuDetail(demandToken)
    function percent(value) { return typeof value==="number"&&Number.isFinite(value)?value.toFixed(2)+" %":"N/A"; }
    function period(value) { return typeof value==="number"&&Number.isFinite(value)?Math.round(value)+" ms":"N/A"; }

    component Heading: CpuPlusMemoryReadout {
        width:parent.width;color:Colors.magenta;font.pixelSize:11;wrapMode:Text.Wrap
    }
    component Reading: CpuPlusMemoryReadout {
        width:parent.width;color:Colors.white;font.pixelSize:10;wrapMode:Text.Wrap
    }
    // The same 24px inset instrument as MEMORY and STORAGE, using the
    // existing normalized meter and presentation-only observation motion.
    component PressureLine: Column {
        id:line
        required property string caption
        required property color ink
        property var value:null
        property string explanation:""
        readonly property bool known: typeof value==="number" && Number.isFinite(value)
        readonly property real fraction: known ? Math.max(0,Math.min(100,value))/100 : 0
        width:parent.width;spacing:2
        Row {
            width:parent.width;height:14;spacing:4
            CpuPlusMemoryReadout {
                width:Math.max(0,parent.width-readback.width-parent.spacing);height:parent.height
                verticalAlignment:Text.AlignVCenter;text:line.caption;color:line.ink
                font.pixelSize:10;elide:Text.ElideRight
            }
            CpuPlusMemoryReadout {
                id:readback;width:Math.min(parent.width*.63,Math.max(62,implicitWidth));height:parent.height
                verticalAlignment:Text.AlignVCenter
                text:line.explanation||pane.percent(line.value);color:line.known?line.ink:Colors.white
                font.pixelSize:10;fontSizeMode:Text.HorizontalFit;minimumPixelSize:8;horizontalAlignment:Text.AlignRight
            }
        }
        ObservedGaugeMotion {
            id:motion
            observation:({
                key:pane.demandToken+"/"+line.objectName,
                known:line.known,fraction:line.fraction,
                active:pane.visible&&line.visible,state:"host-pressure"
            })
        }
        Rectangle {
            width:parent.width;height:24;color:Colors.black;clip:true
            WeatherDataMeter {
                objectName:line.objectName+"Bar"
                fillObjectName:line.objectName+"Fill"
                anchors.fill:parent;borderColor:line.ink
                fillColor:Qt.rgba(line.ink.r,line.ink.g,line.ink.b,.85)
                trackColor:line.known?Qt.rgba(line.ink.r,line.ink.g,line.ink.b,.22):"transparent"
                fraction:motion.displayedFraction
            }
        }
    }

    NeonScrollPaneV2 {
        id:body;objectName:"cpuplusCpuDetailScroll"
        anchors.fill:parent;availableExtent:height;contentExtent:column.implicitHeight+4
        Column {
            id:column;width:Math.max(0,parent.width-22);spacing:6
            Heading{text:"PRESSURE // HOST PSI"}
            // Stable two-line status band: the freshness marker may change
            // while the last complete sample remains visible, never moving
            // the instruments underneath. Full text remains available.
            Column {
                id:intervalStatus
                objectName:"cpuplusPsiStatus"
                width:parent.width;height:28;spacing:0
                readonly property string stateText:pane.sample
                    ? (pane.telemetry.loading?"UPDATING, LAST COMPLETE":"LAST COMPLETE")
                    : (pane.telemetry.loading?"WAITING FOR SHARED OBSERVATION":"NO CONFIRMED OBSERVATION // N/A")
                readonly property string intervalText:"INTERVAL // "+(pane.sample?pane.period(pane.sample.intervalMs):"N/A")
                    +(pane.sample&&pane.telemetry.cpuDetailSampleAt>0?" / "+Qt.formatTime(new Date(pane.telemetry.cpuDetailSampleAt),"HH:mm:ss"):"")
                readonly property string fullReadout:stateText+" // "+intervalText
                Accessible.role:Accessible.StaticText
                Accessible.name:fullReadout
                Controls.ToolTip.visible:statusHover.hovered
                Controls.ToolTip.text:fullReadout
                HoverHandler{id:statusHover}
                Reading {
                    objectName:"cpuplusPsiFreshnessText"
                    width:parent.width;height:14;clip:true
                    text:intervalStatus.stateText;wrapMode:Text.NoWrap;elide:Text.ElideRight
                    color:pane.sample?(pane.telemetry.loading?Colors.orange:Colors.cyan):Colors.orange
                    Accessible.ignored:true
                }
                Reading {
                    objectName:"cpuplusPsiIntervalText"
                    width:parent.width;height:14;clip:true
                    text:intervalStatus.intervalText;wrapMode:Text.NoWrap;elide:Text.ElideRight
                    Accessible.ignored:true
                }
            }
            Reading{text:"SOME = AT LEAST ONE STALLED TASK. FULL = ALL NON-IDLE TASKS STALLED.";color:Colors.cyan}
            Repeater {
                model:[{key:"cpu",label:"CPU",ink:Colors.resourceColor("CPU")},
                       {key:"memory",label:"MEMORY",ink:Colors.resourceColor("MEMORY")},
                       {key:"io",label:"I/O",ink:Colors.cyan}]
                delegate:Column {
                    required property var modelData
                    width:parent.width;spacing:2
                    readonly property var pressure:pane.sample?.pressurePercent?.[modelData.key]??null
                    Heading{text:modelData.label;color:modelData.ink}
                    PressureLine {
                        objectName:"cpuplusPsi_"+modelData.key+"_some"
                        caption:"SOME";ink:parent.modelData.ink;value:parent.pressure?.some??null
                    }
                    PressureLine {
                        objectName:"cpuplusPsi_"+modelData.key+"_full"
                        caption:"FULL";ink:parent.modelData.ink;value:modelData.key==="cpu"?null:parent.pressure?.full??null
                        explanation:modelData.key==="cpu"?"N/A // HOST":""
                    }
                    Reading {
                        visible:modelData.key==="cpu";text:"CPU FULL IS UNDEFINED AT HOST SCOPE (KERNEL COMPATIBILITY ZERO IS NOT A MEASUREMENT)."
                        color:Colors.white
                    }
                }
            }
            Rectangle{width:parent.width;height:1;color:Colors.cyan}
            Heading{text:"THREADS // SELECTED PROCESS"}
            Reading {
                text:"SELECT THREADS ON A CPU CONTRIBUTOR TO INSPECT ITS EXACT PID / BIRTH. CPU % = ONE LOGICAL CORE OVER THE MEASURED INTERVAL; TICK RESOLUTION CAN SLIGHTLY EXCEED 100%."
                color:Colors.cyan
            }
            Row{
                width:parent.width;spacing:4
                Reading {
                    width:Math.max(0,parent.width-clear.width-parent.spacing)
                    text:pane.targetValid?String(pane.target.comm||"PROCESS")+" // PID "+pane.target.pid:"NO PROCESS SELECTED"
                    color:Colors.yellow
                }
                ModeButton{
                    id:clear;objectName:"cpuplusCpuThreadClear";width:58;height:24;textOnly:true;labelText:"CLEAR"
                    enabled:pane.targetValid;onTriggered:pane.clearTargetRequested()
                }
            }
            Reading {
                objectName:"cpuplusCpuThreadStatus"
                text:!pane.targetValid?"CHOOSE A MEASURED CONTRIBUTOR":!pane.sample?"WAITING FOR EXACT BIRTH"
                    :pane.sample.threadStatus==="retired"?"PROCESS EXITED OR PID BIRTH CHANGED"
                    :pane.sample.threadStatus==="unavailable"?"THREAD COUNTERS UNAVAILABLE"
                    :String(pane.sample.sampledThreads)+" / "+String(pane.sample.threadCount)+" THREADS SAMPLED"
                        +(pane.sample.bounded?" // BOUNDED LIST":"")
                color:pane.sample?.threadStatus==="retired"||pane.sample?.threadStatus==="unavailable"?Colors.orange:Colors.white
            }
            Repeater {
                model:pane.targetValid&&pane.sample&&Array.isArray(pane.sample.threads)?pane.sample.threads:[]
                delegate:Rectangle {
                    required property var modelData
                    objectName:"cpuplusCpuThread_"+modelData.tid
                    width:parent.width;height:38;color:Colors.black;border.width:1;border.color:Colors.cyan
                    Column {
                        anchors.fill:parent;anchors.margins:3;spacing:1
                        Row {
                            width:parent.width;spacing:3
                            GohuText {
                                width:Math.max(0,parent.width-rate.width-parent.spacing);height:15
                                text:String(modelData.comm)+" ["+modelData.tid+"]";textFormat:Text.PlainText
                                color:Colors.white;font.pixelSize:10;elide:Text.ElideRight
                            }
                            CpuPlusMemoryReadout {
                                id:rate;width:64;height:15;text:pane.percent(modelData.cpuPercent);color:Colors.yellow
                                font.pixelSize:10;horizontalAlignment:Text.AlignRight
                            }
                        }
                        CpuPlusMemoryReadout {
                            width:parent.width;height:14;font.pixelSize:9
                            text:modelData.role+" // "+(modelData.status==="retired"?"RETIRED":modelData.cpuPercent===null?"WAITING / N/A":pane.period(modelData.intervalMs))
                            color:Colors.cyan;elide:Text.ElideRight
                        }
                    }
                }
            }
        }
    }
}
