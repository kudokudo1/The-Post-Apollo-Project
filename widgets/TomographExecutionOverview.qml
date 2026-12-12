import QtQuick
import "../components"

Item {
    id: root
    property var rows: []
    property string order: "handler"
    signal orderRequested(string value)
    function measured(row) {
        return order==="attempts" ? row.attempts : order==="max" ? row.handlerMaxMs : row.handlerMs
    }
    readonly property bool wideLayout: width >= 760
    readonly property real scaleMaximum: Math.max(1,...rows.map(row=>measured(row)===null?0:measured(row)))
    NeonScrollPaneV2 {
        anchors.fill: parent
        contentExtent: body.implicitHeight
        Column {
            id: body
            width: Math.max(0,parent.width-24)
            spacing: 10
            GohuText {
                width: parent.width
                text: "EXECUTION"
                color: Colors.orange
                font.pixelSize: root.wideLayout ? 20 : 14
            }
            GohuText {
                width: parent.width
                text: "Which collection path has performed the most work since its owner started? Select a measurement below."
                color: Colors.white
                font.pixelSize: root.wideLayout ? 16 : 12
                wrapMode: Text.Wrap
            }
            Row {
                width: Math.min(parent.width,root.wideLayout ? 540 : 360)
                height: root.wideLayout ? 38 : 28
                spacing: 3
                Repeater {
                    model: [{id:"handler",label:"TOTAL ms"},{id:"attempts",label:"ATTEMPTS"},{id:"max",label:"MAX ms"}]
                    delegate: ActionButton {
                        required property var modelData
                        width: (parent.width-6)/3
                        height: parent.height
                        labelPixelSize: root.wideLayout ? 14 : 11
                        label: modelData.label
                        accentColor: Colors.orange
                        selected: root.order===modelData.id
                        acceptedButtons: Qt.LeftButton
                        onLeftClicked: root.orderRequested(modelData.id)
                    }
                }
            }
            GohuText {
                width: parent.width
                text: root.order==="attempts" ? "Collection attempts, not confirmed process launches." : root.order==="max" ? "Longest measured synchronous completion handler." : "Accumulated time spent in synchronous completion handlers."
                color: Colors.white
                font.pixelSize: root.wideLayout ? 14 : 11
                wrapMode: Text.Wrap
            }
            GohuText {
                width: parent.width
                visible: root.rows.length===0
                text: "No reading yet. Press READ ACCOUNTING to capture the available measurements."
                color: Colors.white
                font.pixelSize: root.wideLayout ? 16 : 12
                wrapMode: Text.Wrap
            }
            Grid {
                id: results
                width: body.width
                columns: root.wideLayout ? 2 : 1
                spacing: 12
                Repeater {
                model: root.rows
                delegate: SectionFrame {
                    id: entry
                    required property var modelData
                    readonly property var measuredValue: root.measured(modelData)
                    width: Math.max(0,(results.width-results.spacing*(results.columns-1))/results.columns)
                    height: contents.implicitHeight+16
                    inset: 8
                    borderColor: Colors.orange
                    fillColor: Colors.black
                    Column {
                        id: contents
                        width: parent.width
                        spacing: 7
                        Item {
                            width: parent.width
                            height: heading.implicitHeight
                            GohuText {
                                id: heading
                                width: parent.width
                                text: entry.modelData.label
                                color: Colors.orange
                                font.pixelSize: root.wideLayout ? 16 : 12
                                wrapMode: Text.Wrap
                            }
                            TextHashGlow { safeSource: heading; foregroundColor: heading.color }
                        }
                        GohuText {
                            width: parent.width
                            text: entry.measuredValue===null ? "Not measured" : String(entry.measuredValue)+(root.order==="attempts"?" attempts":" ms")
                            color: Colors.white
                            font.pixelSize: root.wideLayout ? 30 : 18
                            wrapMode: Text.Wrap
                        }
                        Rectangle {
                            width: parent.width
                            height: root.wideLayout ? 16 : 9
                            color: Colors.black
                            border.width: 1
                            border.color: Colors.orange
                            visible: entry.measuredValue!==null
                            Rectangle {
                                x: 1; y: 1
                                height: Math.max(0,parent.height-2)
                                width: Math.max(0,parent.width-2)*(entry.measuredValue===null?0:entry.measuredValue/root.scaleMaximum)
                                color: Colors.orange
                            }
                        }
                        GohuText {
                            width: parent.width
                            text: "Completed attempts: "+(entry.modelData.settled===null?"not measured":entry.modelData.settled)
                            color: Colors.white
                            font.pixelSize: root.wideLayout ? 14 : 11
                            wrapMode: Text.Wrap
                        }
                        GohuText {
                            width: parent.width
                            text: "Timed handlers: "+(entry.modelData.handlerSamples===null?"not measured":entry.modelData.handlerSamples)
                            color: Colors.white
                            font.pixelSize: root.wideLayout ? 14 : 11
                            wrapMode: Text.Wrap
                        }
                    }
                }
            }
            }
            GohuText {
                width: parent.width
                text: "Bars compare the selected value against the largest measured value in this reading. Owner lifetimes may differ. Duration is wall-clock time, not CPU usage. This is not a live utilization chart."
                color: Colors.white
                font.pixelSize: root.wideLayout ? 14 : 11
                wrapMode: Text.Wrap
            }
        }
    }
}
