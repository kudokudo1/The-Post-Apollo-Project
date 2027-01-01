import QtQuick
import "../components"

Item {
    id: root
    property var snapshot: null
    readonly property bool wideLayout: width >= 760
    NeonScrollPaneV2 {
        anchors.fill: parent
        contentExtent: body.implicitHeight
        Column {
            id: body
            width: Math.max(0,parent.width-24)
            spacing: 10
            GohuText {
                width: parent.width
                text: "MEMORY • RETAINED DATA"
                color: Colors.magenta
                font.pixelSize: root.wideLayout ? 20 : 14
            }
            GohuText {
                width: parent.width
                text: "These counts describe data structures held by each sampler. They do not measure allocated RAM."
                color: Colors.white
                font.pixelSize: root.wideLayout ? 16 : 12
                wrapMode: Text.Wrap
            }
            SectionFrame {
                width: body.width
                height: limits.implicitHeight+16
                inset: 8
                borderColor: Colors.magenta
                fillColor: Colors.black
                Column {
                    id: limits
                    width: parent.width
                    spacing: 6
                    GohuText { width: parent.width; text: "ACTUAL MEMORY"; color: Colors.magenta; font.pixelSize: root.wideLayout ? 17 : 13 }
                    GohuText { width: parent.width; text: "Not measured"; color: Colors.white; font.pixelSize: root.wideLayout ? 28 : 18 }
                    GohuText {
                        width: parent.width
                        text: "Heap and collector buffer byte counts are not provided by this owner. Entry counts cannot be converted into RAM usage without additional measurement."
                        color: Colors.white
                        font.pixelSize: root.wideLayout ? 14 : 11
                        wrapMode: Text.Wrap
                    }
                }
            }
            Grid {
                id: ownerGrid
                width: body.width
                columns: root.wideLayout ? 2 : 1
                spacing: 12
                Repeater {
                model: [{id:"primary",label:"PRIMARY SAMPLER"},{id:"cpuDetail",label:"APOLLO CONSOLE DETAIL SAMPLER"}]
                delegate: SectionFrame {
                    id: owner
                    required property var modelData
                    readonly property var usage: root.snapshot && root.snapshot.usage ? root.snapshot.usage[modelData.id] : null
                    width: Math.max(0,(ownerGrid.width-ownerGrid.spacing*(ownerGrid.columns-1))/ownerGrid.columns)
                    height: contents.implicitHeight+16
                    inset: 8
                    borderColor: Colors.magenta
                    fillColor: Colors.black
                    Column {
                        id: contents
                        width: parent.width
                        spacing: 9
                        Item {
                            width: parent.width
                            height: heading.implicitHeight
                            GohuText { id: heading; width: parent.width; text: owner.modelData.label; color: Colors.magenta; font.pixelSize: root.wideLayout ? 17 : 13; wrapMode: Text.Wrap }
                            TextHashGlow { safeSource: heading; foregroundColor: heading.color }
                        }
                        Repeater {
                            model: [
                                ["Process rows","rowCount","Process measurement records currently retained."],
                                ["Census CPU entries","snapshotCpuEntries","CPU counter entries used for comparison with a later census."],
                                ["Census I/O entries","snapshotIoEntries","I/O counter entries used for comparison with a later census."],
                                ["Mini CPU entries","miniCpuEntries","CPU counter entries retained for short-history collection."],
                                ["Mini I/O entries","miniIoEntries","I/O counter entries retained for short-history collection."],
                                ["Detail request fields","detailRequestFields","Fields in the selected-process detail request."],
                                ["Detail baseline","detailBaselinePresent","Whether a previous detail sample exists for comparison."]
                            ]
                            delegate: Column {
                                required property var modelData
                                readonly property var reading: owner.usage ? owner.usage[modelData[1]] : null
                                width: contents.width
                                spacing: 4
                                Row {
                                    width: parent.width
                                    GohuText { width: parent.width*0.65; text: modelData[0]; color: Colors.magenta; font.pixelSize: root.wideLayout ? 16 : 12; wrapMode: Text.Wrap }
                                    GohuText {
                                        width: parent.width*0.35
                                        text: reading===null||reading===undefined ? "—" : typeof reading==="boolean" ? (reading?"Present":"Absent") : String(reading)
                                        color: Colors.white
                                        font.pixelSize: root.wideLayout ? 17 : 13
                                        horizontalAlignment: Text.AlignRight
                                    }
                                }
                                GohuText { width: parent.width; text: modelData[2]; color: Colors.white; font.pixelSize: root.wideLayout ? 14 : 11; wrapMode: Text.Wrap }
                                Rectangle { width: parent.width; height: 1; color: Colors.magenta; opacity: 0.3 }
                            }
                        }
                    }
                }
            }
            }
        }
    }
}
