import QtQuick
import "../components"

Item {
    id: root
    property var rows: []
    property string order: "handler"
    signal orderRequested(string value)
    NeonScrollPaneV2 {
        anchors.fill: parent
        contentExtent: body.implicitHeight
        Column {
            id: body
            width: Math.max(0,parent.width-24)
            spacing: 5
            GohuText {
                width: parent.width
                text: "EXECUTION OVERVIEW // OWNER LIFETIME"
                color: Colors.magenta
                font.pixelSize: 12
                wrapMode: Text.Wrap
            }
            Row {
                width: parent.width
                height: 26
                spacing: 3
                Repeater {
                    model: [{id:"handler",label:"TOTAL ms"},{id:"attempts",label:"ATTEMPTS"},{id:"max",label:"MAX ms"}]
                    delegate: ActionButton {
                        required property var modelData
                        width: (body.width-6)/3
                        height: 26
                        label: modelData.label
                        selected: root.order===modelData.id
                        acceptedButtons: Qt.LeftButton
                        onLeftClicked: root.orderRequested(modelData.id)
                    }
                }
            }
            GohuText {
                width: parent.width
                visible: root.rows.length===0
                text: "NO SNAPSHOT // READ ACCOUNTING"
                color: Colors.yellow
                font.pixelSize: 11
                wrapMode: Text.Wrap
            }
            Repeater {
                model: root.rows
                delegate: Column {
                    id: entry
                    required property var modelData
                    width: body.width
                    spacing: 3
                    GohuText {
                        width: parent.width
                        text: entry.modelData.label
                        color: Colors.magenta
                        font.pixelSize: 12
                        wrapMode: Text.Wrap
                    }
                    GohuText {
                        width: parent.width
                        text: "ATTEMPTS "+(entry.modelData.attempts===null?"--":entry.modelData.attempts)+" / SETTLED "+(entry.modelData.settled===null?"--":entry.modelData.settled)
                        color: Colors.cyan
                        font.pixelSize: 11
                        wrapMode: Text.Wrap
                    }
                    GohuText {
                        width: parent.width
                        text: "HANDLER TOTAL "+(entry.modelData.handlerMs===null?"--":entry.modelData.handlerMs)+" ms / MAX "+(entry.modelData.handlerMaxMs===null?"--":entry.modelData.handlerMaxMs)+" ms"
                        color: Colors.white
                        font.pixelSize: 11
                        wrapMode: Text.Wrap
                    }
                    GohuText {
                        width: parent.width
                        text: "TIMED "+(entry.modelData.handlerSamples===null?"--":entry.modelData.handlerSamples)+" / CLOCK REJECTS "+(entry.modelData.handlerRejected===null?"--":entry.modelData.handlerRejected)+" / SETTLEMENT MAX "+(entry.modelData.settlementMaxMs===null?"--":entry.modelData.settlementMaxMs)+" ms"
                        color: Colors.white
                        font.pixelSize: 10
                        wrapMode: Text.Wrap
                    }
                    Rectangle { width: parent.width; height: 1; color: Colors.cyan; opacity: 0.5 }
                }
            }
            GohuText {
                width: parent.width
                text: "RANKED BY SELECTED MEASURED VALUE // UNKNOWN LAST. OWNER LIFETIMES MAY DIFFER. HANDLER TOTALS ARE WALL-CLOCK ESTIMATES, NOT CPU TIME OR CURRENT LOAD."
                color: Colors.white
                font.pixelSize: 10
                wrapMode: Text.Wrap
            }
        }
    }
}
