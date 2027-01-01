import QtQuick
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
    component PressureLine: Item {
        id:line
        required property string caption
        property var value:null
        property string explanation:""
        width:parent.width;height:24
        Row {
            anchors.left:parent.left;anchors.right:parent.right;anchors.top:parent.top;spacing:4
            CpuPlusMemoryReadout {
                width:Math.max(0,parent.width-readback.width-parent.spacing);height:12;text:line.caption;color:Colors.cyan
                font.pixelSize:10;elide:Text.ElideRight
            }
            CpuPlusMemoryReadout {
                id:readback;width:Math.min(parent.width*.63,Math.max(62,implicitWidth));height:12
                text:line.explanation||pane.percent(line.value);color:line.value===null?Colors.white:Colors.yellow
                font.pixelSize:9;fontSizeMode:Text.HorizontalFit;minimumPixelSize:7;horizontalAlignment:Text.AlignRight
            }
        }
        Rectangle {
            anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom;anchors.bottomMargin:2;height:6
            color:Colors.black;border.color:Colors.cyan;border.width:1
            Rectangle {
                x:1;y:1;height:parent.height-2
                width:typeof line.value==="number"?Math.max(0,parent.width-2)*Math.max(0,Math.min(100,line.value))/100:0
                color:Colors.yellow
            }
        }
    }

    NeonScrollPaneV2 {
        id:body;objectName:"cpuplusCpuDetailScroll"
        anchors.fill:parent;availableExtent:height;contentExtent:column.implicitHeight+4
        Column {
            id:column;width:Math.max(0,parent.width-22);spacing:6
            Heading{text:"PRESSURE // HOST PSI"}
            Reading{
                text:pane.sample?"INTERVAL // "+pane.period(pane.sample.intervalMs)
                    +(pane.telemetry.loading?" // UPDATING, LAST COMPLETE":" // LAST COMPLETE")
                    +(pane.telemetry.cpuDetailSampleAt>0?" / "+Qt.formatTime(new Date(pane.telemetry.cpuDetailSampleAt),"HH:mm:ss"):"")
                    :pane.telemetry.loading?"WAITING FOR SHARED OBSERVATION":"NO CONFIRMED OBSERVATION // N/A"
            }
            Reading{text:"SOME = AT LEAST ONE STALLED TASK. FULL = ALL NON-IDLE TASKS STALLED.";color:Colors.cyan}
            Repeater {
                model:[{key:"cpu",label:"CPU"},{key:"memory",label:"MEMORY"},{key:"io",label:"I/O"}]
                delegate:Column {
                    required property var modelData
                    width:parent.width;spacing:2
                    readonly property var pressure:pane.sample?.pressurePercent?.[modelData.key]??null
                    Heading{text:modelData.label}
                    PressureLine {
                        objectName:"cpuplusPsi_"+modelData.key+"_some"
                        caption:"SOME";value:parent.pressure?.some??null
                    }
                    PressureLine {
                        objectName:"cpuplusPsi_"+modelData.key+"_full"
                        caption:"FULL";value:modelData.key==="cpu"?null:parent.pressure?.full??null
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
