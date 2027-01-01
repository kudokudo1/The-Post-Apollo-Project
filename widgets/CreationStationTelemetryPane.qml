import QtQuick
import "../components"
import "appcontrol" as Graph
import "../services/system" as System

Item {
    id:pane
    objectName:"creationStationTelemetryPane"
    required property var draft
    property var paletteDraft:null
    readonly property var labels:({cpu:"CPU %",mem:"Memory %",io:"I/O index",gridLines:"Grid lines",gridOpacity:"Grid alpha",fillOpacity:"Fill alpha",lineWidth:"Trace width",glowWidth:"Glow width",glowOpacity:"Glow alpha",range:"Min range",slots:"History slots"})
    System.GraphHistory {id:teleGeometry}
    Flickable {
        id:work
        objectName:"creationStationTelemetryWorkspace"
        anchors.fill:parent;anchors.rightMargin:vertical.reservedExtent+3;anchors.bottomMargin:horizontal.reservedExtent+3
        contentWidth:Math.max(width,730);contentHeight:Math.max(height,342)
        clip:true;boundsBehavior:Flickable.StopAtBounds
        flickableDirection:Flickable.AutoFlickDirection
        Row {
            width:work.contentWidth;height:work.contentHeight;spacing:7
            SectionFrame {
                width:132;height:parent.height;inset:4
                fillColor:Colors.black;fillOpacity:.4;borderColor:Colors.white;borderOpacity:.35
                Column {
                    anchors.fill:parent;spacing:4
                    GohuText {width:parent.width;height:16;text:"CATALOG // SAMPLE";color:Colors.white;font.pixelSize:10}
                    Repeater {
                        model:pane.draft.metricIds
                        ModeButton {
                            required property string modelData
                            objectName:"creationStationTelemetryMetric_"+modelData
                            width:parent.width;height:25;textOnly:true;bordered:false
                            labelText:pane.labels[modelData];selected:pane.draft.metric===modelData
                            onTriggered:pane.draft.selectMetric(modelData)
                        }
                    }
                    GohuText {
                        width:parent.width;wrapMode:Text.Wrap;font.pixelSize:9;color:Colors.cyan
                        text:"Synthetic normalized samples only. Actual APOLLO CONSOLE / KillStore graph renderer; no live collection."
                    }
                }
            }
            SectionFrame {
                id:preview
                width:parent.width-132-controls.width-14;height:parent.height;inset:5
                fillColor:Colors.black;fillOpacity:.5;borderColor:Colors.white;borderOpacity:.35
                Column {
                    anchors.fill:parent;spacing:5
                    GohuText {
                        width:parent.width;height:20;text:"TELEMETRY // "+pane.labels[pane.draft.metric]
                        color:Colors.white;font.pixelSize:10;elide:Text.ElideRight
                        rightPadding:70
                        CreationStationEditorHistoryButtons {owner:pane.draft;namePrefix:"creationStationTelemetryHistory";anchors.right:parent.right;anchors.verticalCenter:parent.verticalCenter;height:20}
                    }
                    SectionFrame {
                        id:stage;objectName:"creationStationTelemetryStage"
                        width:parent.width;height:Math.max(100,parent.height-128);inset:7
                        fillColor:Colors.black;borderColor:Colors.cyan;borderOpacity:.35
                        Graph.ProcessMiniGraph {
                            id:graph
                            objectName:"creationStationTelemetryGraph"
                            anchors.fill:parent
                            geometry:teleGeometry
                            readHistory:()=>pane.draft.samples
                            readMetricHistory:key=>[]
                            metricRange:key=>pane.draft.style.range
                            showingTask:pane.visible
                            taskIdentity:"creation-station-synthetic"
                            metricKey:pane.draft.metric
                            graphRange:pane.draft.style.range
                            historyLimit:pane.draft.style.slots
                            historyRevision:pane.draft.revision
                            scrollDuration:0
                            accent:pane.draft.style.trace
                            gridLineCount:pane.draft.style.gridLines
                            gridOpacity:pane.draft.style.gridOpacity/1000
                            gridColorOverride:pane.draft.style.grid
                            traceFillOpacity:pane.draft.style.fillOpacity/1000
                            traceFillColorOverride:pane.draft.style.fill
                            traceLineWidth:pane.draft.style.lineWidth/10
                            traceGlowWidth:pane.draft.style.glowWidth/10
                            traceGlowOpacity:pane.draft.style.glowOpacity/1000
                            traceFillShape:pane.draft.style.fillShape
                        }
                    }
                    GohuText {
                        width:parent.width;height:20;elide:Text.ElideRight;color:Colors.cyan;font.pixelSize:10
                        text:"MIN "+pane.draft.minimum.toFixed(1)+" // MAX "+pane.draft.maximum.toFixed(1)+" // "+pane.draft.samples.length+" SAMPLES"
                    }
                    GohuText {
                        width:parent.width;height:30;wrapMode:Text.Wrap;color:Colors.white;font.pixelSize:9
                        text:"AUTO-RANGE // Minimum span "+pane.draft.style.range+"; renderer expands for sample bounds."
                    }
                    Row {
                        width:parent.width;height:25;spacing:4
                        ActionButton {objectName:"creationStationTelemetryNext";width:(parent.width-4)*.6;height:parent.height;label:"NEXT SAMPLE";onTriggered:pane.draft.advance()}
                        ActionButton {objectName:"creationStationTelemetryReset";width:(parent.width-4)*.4;height:parent.height;label:"RESET";onTriggered:pane.draft.reset()}
                    }
                    GohuText {width:parent.width;height:15;text:"LOCAL PREVIEW // NO MONITOR OR ACTUATOR";font.pixelSize:9;color:Colors.cyan;elide:Text.ElideRight}
                }
            }
            SectionFrame {
                id:controls
                width:245;height:parent.height;inset:4
                fillColor:Colors.black;fillOpacity:.4;borderColor:Colors.white;borderOpacity:.35
                Column {
                    anchors.fill:parent;spacing:3
                    GohuText {width:parent.width;height:14;text:"STYLE // ACTUAL GRAPH";font.pixelSize:10;color:Colors.white}
                    Row {
                        width:parent.width;height:23;spacing:3
                        Repeater {
                            model:["trace","grid","fill"]
                            ModeButton {
                                required property string modelData
                                objectName:"creationStationTelemetryInk_"+modelData
                                width:(parent.width-6)/3;height:parent.height;textOnly:true;labelText:modelData.toUpperCase()
                                selected:pane.draft.selectedInk===modelData;onTriggered:pane.draft.selectInk(modelData)
                            }
                        }
                    }
                    Row {
                        width:parent.width;height:24;spacing:3
                        SurfaceFrame {
                            width:Math.max(1,parent.width-44);height:parent.height;fillColor:Colors.black;borderColor:Colors.cyan
                            PromptCompactInput {
                                objectName:"creationStationTelemetryColor";anchors.fill:parent;anchors.margins:3
                                text:pane.draft.style[pane.draft.selectedInk];color:Colors.white;maximumLength:7;useNativeCaret:false
                                verticalAlignment:TextInput.AlignVCenter;accessibleName:"Graph ink hex"
                                onTextEdited:if(/^#[0-9a-fA-F]{6}$/.test(text))pane.draft.set(pane.draft.selectedInk,text)
                            }
                        }
                        SurfaceFrame {width:41;height:parent.height;fillColor:pane.draft.style[pane.draft.selectedInk];borderColor:pane.draft.style[pane.draft.selectedInk]}
                    }
                    Row {
                        width:parent.width;height:21;spacing:3
                        Repeater {
                            model:[Colors.cyan,Colors.magenta,Colors.yellow,Colors.orange,Colors.green,Colors.white]
                            CreationStationSwatchButton {
                                swatchInk:modelData
                                required property var modelData;required property int index
                                objectName:"creationStationTelemetrySwatch_"+index
                                width:(parent.width-15)/6;height:parent.height;label:"◆";accentColor:modelData
                                onTriggered:{forceActiveFocus();pane.draft.set(pane.draft.selectedInk,String(modelData))}
                            }
                        }
                    }
                    Row {
                        width:parent.width;height:23;spacing:3
                        Repeater {
                            model:["segment","point"]
                            ModeButton {
                                required property string modelData
                                objectName:"creationStationTelemetryShape_"+modelData
                                width:(parent.width-3)/2;height:parent.height;textOnly:true
                                labelText:modelData==="segment"?"Segment fill":"Point fill"
                                selected:pane.draft.style.fillShape===modelData
                                onTriggered:pane.draft.set("fillShape",modelData)
                            }
                        }
                    }
                    Repeater {
                        model:Object.keys(pane.draft.limits)
                        Row {
                            required property string modelData
                            width:parent.width;height:24;spacing:3
                            GohuText {width:65;height:parent.height;text:pane.labels[modelData];font.pixelSize:9;color:Colors.white;verticalAlignment:Text.AlignVCenter}
                            SelectorSlider {
                                objectName:"creationStationTelemetryParameter_"+modelData
                                width:Math.max(1,parent.width-105);height:parent.height
                                selectorProfile:"step";horizontalLayout:true
                                minimumValue:pane.draft.limits[modelData][0];maximumValue:pane.draft.limits[modelData][1]
                                valueStep:1;currentValue:pane.draft.style[modelData];showIndexReadout:false
                                responsiveHardware:true;accentColor:Colors.cyan
                                Accessible.name:pane.labels[modelData];onValueRequested:v=>pane.draft.set(modelData,Math.round(v))
                            }
                            GohuText {width:34;height:parent.height;text:String(pane.draft.style[modelData]);color:Colors.cyan;font.pixelSize:9;verticalAlignment:Text.AlignVCenter;horizontalAlignment:Text.AlignRight}
                        }
                    }
                }
            }
        }
    }
    NeonScrollBar {
        id:vertical;objectName:"creationStationTelemetryVerticalScrollbar";flickable:work;geometryMode:"viewport"
        x:work.x+work.width+3;y:work.y;height:work.height;visible:scrollable;preserveDragOffset:true;accountForContentOrigin:true;protectHandleDragFromAncestor:true;handleStyle:"star"
    }
    NeonScrollBar {
        id:horizontal;objectName:"creationStationTelemetryHorizontalScrollbar";flickable:work;orientation:Qt.Horizontal;geometryMode:"viewport"
        x:work.x;y:work.y+work.height+3;width:work.width;visible:scrollable;preserveDragOffset:true;accountForContentOrigin:true;protectHandleDragFromAncestor:true
    }
}
