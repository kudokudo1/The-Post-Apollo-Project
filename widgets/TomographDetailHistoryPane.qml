import QtQuick
import "../components"

Item {
    id: root
    property var snapshot: null
    NeonScrollPaneV2 {
        anchors.fill: parent
        contentExtent: body.implicitHeight
        Column {
            id: body
            width: Math.max(0,parent.width-24)
            spacing: 5
            Repeater {
                model: [{id:"appControl",label:"APP CONTROL"},{id:"cpuPlus",label:"APOLLO CONSOLE"}]
                delegate: Column {
                    id: owner
                    required property var modelData
                    readonly property var usage: root.snapshot && root.snapshot.usage ? root.snapshot.usage[modelData.id] : null
                    width: body.width
                    spacing: 4
                    GohuText {
                        width: parent.width
                        text: owner.modelData.label
                        color: Colors.magenta
                        font.pixelSize: 12
                    }
                    Repeater {
                        model: [["HISTORY ARRAYS","arrays"],["RETAINED SAMPLES","samples"],["LIMIT PER SERIES","limitPerSeries"],["OVER-LIMIT SERIES","overLimitSeries"],["SELECTION RETAINED","selectionRetained"]]
                        delegate: Row {
                            required property var modelData
                            width: owner.width
                            GohuText {
                                width: parent.width*0.65
                                text: modelData[0]
                                color: Colors.cyan
                                font.pixelSize: 11
                                wrapMode: Text.Wrap
                            }
                            GohuText {
                                width: parent.width*0.35
                                text: !owner.usage ? "--" : typeof owner.usage[modelData[1]]==="boolean" ? (owner.usage[modelData[1]]?"YES":"NO") : String(owner.usage[modelData[1]])
                                color: modelData[1]==="overLimitSeries" && owner.usage && owner.usage.overLimitSeries>0 ? Colors.orange : Colors.white
                                font.pixelSize: 12
                                horizontalAlignment: Text.AlignRight
                            }
                        }
                    }
                    Rectangle { width: parent.width; height: 1; color: Colors.cyan; opacity: 0.5 }
                }
            }
            GohuText {
                width: parent.width
                text: "ALLOCATED SLOTS / HEAP BYTES // UNKNOWN"
                color: Colors.white
                font.pixelSize: 11
                wrapMode: Text.Wrap
            }
            GohuText {
                width: parent.width
                text: "SELECTED DETAIL ONLY // SHARED MINI HISTORY EXCLUDED"
                color: Colors.white
                font.pixelSize: 10
                wrapMode: Text.Wrap
            }
        }
    }
}
