import QtQuick
import "../components"

Item {
    id: root
    property var comparisonRows: []
    property string referenceTime: ""
    property string latestTime: ""
    readonly property bool wideLayout: width >= 760
    function display(value,unit) {
        return value===null||value===undefined ? "Not measured" : String(value)+(unit?" "+unit:"");
    }
    implicitHeight: body.implicitHeight
    Column {
        id: body
        width: parent.width
        spacing: 10
        Row {
            width: parent.width
            spacing: 8
            Repeater {
                model: [{label:"SAVED REFERENCE",stamp:root.referenceTime,ink:Colors.magenta},{label:"LATEST READING",stamp:root.latestTime,ink:Colors.cyan}]
                delegate: SectionFrame {
                    required property var modelData
                    width: Math.max(0,(body.width-8)/2)
                    height: stampBody.implicitHeight+16
                    inset: 8
                    borderColor: modelData.ink
                    fillColor: Colors.black
                    Column {
                        id: stampBody
                        width: parent.width
                        spacing: 5
                        GohuText { width: parent.width; text: modelData.label; color: modelData.ink; font.pixelSize: root.wideLayout?16:11; wrapMode: Text.Wrap }
                        GohuText { width: parent.width; text: modelData.stamp||"Not captured"; color: Colors.white; font.pixelSize: root.wideLayout?16:12; wrapMode: Text.Wrap }
                    }
                }
            }
        }
        Grid {
            id: cards
            width: parent.width
            columns: root.wideLayout?2:1
            spacing: 10
            Repeater {
                model: root.comparisonRows
                delegate: SectionFrame {
                    id: section
                    required property var modelData
                    width: Math.max(0,(cards.width-cards.spacing*(cards.columns-1))/cards.columns)
                    height: metricsBody.implicitHeight+16
                    inset: 8
                    borderColor: Colors.cyan
                    fillColor: Colors.black
                    Column {
                        id: metricsBody
                        width: parent.width
                        spacing: 10
                        GohuText { width: parent.width; text: section.modelData.label; color: Colors.cyan; font.pixelSize: root.wideLayout?18:13; wrapMode: Text.Wrap }
                        GohuText {
                            width: parent.width
                            text: section.modelData.status==="observed" ? "Comparable readings" :
                                section.modelData.status==="invalid-clock" ? "Capture a later reading" :
                                section.modelData.status==="counter-reset"||section.modelData.status==="lifetime-unknown-or-changed" ? "Counters cannot be compared across resets or owner lifetimes" :
                                "Comparison not available yet"
                            color: Colors.white
                            font.pixelSize: root.wideLayout?14:11
                            wrapMode: Text.Wrap
                        }
                        Repeater {
                            model: section.modelData.metrics
                            delegate: Column {
                                id: metric
                                required property var modelData
                                width: metricsBody.width
                                spacing: 6
                                GohuText { width: parent.width; text: metric.modelData.label; color: Colors.white; font.pixelSize: root.wideLayout?16:12; wrapMode: Text.Wrap }
                                Row {
                                    width: parent.width
                                    spacing: 4
                                    Repeater {
                                        model: [{label:"REFERENCE",value:metric.modelData.reference,ink:Colors.magenta},{label:"LATEST",value:metric.modelData.latest,ink:Colors.cyan},{label:"CHANGE",value:metric.modelData.difference,ink:Colors.orange}]
                                        delegate: Column {
                                            required property var modelData
                                            width: Math.max(0,(metric.width-8)/3)
                                            spacing: 4
                                            GohuText { width: parent.width; text: modelData.label; color: modelData.ink; font.pixelSize: root.wideLayout?13:10; wrapMode: Text.Wrap }
                                            GohuText { width: parent.width; text: root.display(modelData.value,metric.modelData.unit); color: Colors.white; font.pixelSize: root.wideLayout?18:12; wrapMode: Text.WrapAnywhere }
                                        }
                                    }
                                }
                                Rectangle { width: parent.width; height: 1; color: Colors.cyan; opacity: 0.35 }
                            }
                        }
                        GohuText {
                            visible: section.modelData.rate!==null
                            width: parent.width
                            text: section.modelData.rate===null?"":section.modelData.rate.toFixed(2)+" calls or attempts per second within this window"
                            color: Colors.white
                            font.pixelSize: root.wideLayout?14:11
                            wrapMode: Text.Wrap
                        }
                    }
                }
            }
        }
    }
}
