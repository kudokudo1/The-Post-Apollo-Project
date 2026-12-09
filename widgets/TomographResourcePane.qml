import QtQuick
import "../components"
import "../services/tomograph/ResourceAccounting.js" as Accounting

Item {
    id: root
    property var reader: null
    property var snapshot: ({status:"not-read",usage:null})
    property string readTime: ""
    readonly property var usage: snapshot.usage
    function refresh() {
        snapshot=Accounting.read(reader);
        readTime=new Date().toLocaleTimeString();
    }
    Column {
        anchors.fill: parent
        spacing: 4
        GohuText {
            width: parent.width
            text: "KILL STORE // MINI HISTORY BANK"
            color: Colors.orange
            font.pixelSize: 12
        }
        Row {
            width: parent.width
            height: 26
            spacing: 5
            ActionButton {
                width: 136; height: 26
                label: "READ ACCOUNTING"
                accentColor: Colors.orange
                acceptedButtons: Qt.LeftButton
                onLeftClicked: root.refresh()
            }
            GohuText {
                width: Math.max(0,parent.width-141)
                height: 26
                text: root.snapshot.status.toUpperCase() + (root.readTime ? " // "+root.readTime : "")
                color: Colors.white
                font.pixelSize: 10
                wrapMode: Text.Wrap
                verticalAlignment: Text.AlignVCenter
            }
        }
        NeonScrollPaneV2 {
            width: parent.width
            height: Math.max(0,parent.height-y)
            contentExtent: contents.implicitHeight
            Column {
                id: contents
                width: Math.max(0,parent.width-24)
                spacing: 5
                Row {
                    width: parent.width
                    height: 106
                    spacing: 8
                    // A real bounded ratio only. Unbounded counts stay numeric.
                    AutomotiveDial {
                        width: Math.min(106,parent.width*0.40)
                        height: width
                        faceDiameter: Math.max(0,width-20)
                        powered: !!root.usage && root.usage.allocatedSlots>0
                        fraction: powered ? root.usage.occupiedSlots/root.usage.allocatedSlots : 0
                        accentColor: Colors.cyan
                        structuralColor: Colors.magenta
                        armStyle: "industrial"
                        scaleStyle: "none"
                        showValue: false
                        showSetValue: false
                        showGlow: false
                    }
                    Column {
                        width: Math.max(0,parent.width-Math.min(106,parent.width*0.40)-8)
                        spacing: 4
                        GohuText {
                            width: parent.width
                            text: "SLOT OCCUPANCY"
                            color: Colors.cyan
                            font.pixelSize: 12
                        }
                        GohuText {
                            width: parent.width
                            text: root.usage ? root.usage.occupiedSlots+" / "+root.usage.allocatedSlots : "-- / --"
                            color: Colors.cyan
                            font.pixelSize: 16
                            wrapMode: Text.Wrap
                        }
                        GohuText {
                            width: parent.width
                            text: root.usage && root.usage.allocatedSlots>0 ? (100*root.usage.occupiedSlots/root.usage.allocatedSlots).toFixed(1)+"% OF LOGICAL SLOTS" : "RATIO UNAVAILABLE"
                            color: Colors.white
                            font.pixelSize: 10
                            wrapMode: Text.Wrap
                        }
                    }
                }
                Repeater {
                    model: [
                        ["PROCESS RECORDS","processRecords",Colors.magenta],
                        ["DISCONTINUOUS RECORDS","discontinuousRecords",Colors.orange],
                        ["FAVORITE RECORDS","favoriteRecords",Colors.magenta],
                        ["NUMERIC BUFFERS","numericBuffers",Colors.cyan],
                        ["OBSERVATION BUFFERS","observationBuffers",Colors.cyan],
                        ["RETAINED OBJECTS","retainedObservationObjects",Colors.magenta]
                    ]
                    delegate: Row {
                        required property var modelData
                        width: contents.width
                        GohuText {
                            width: parent.width*0.65
                            text: modelData[0]
                            color: modelData[2]
                            font.pixelSize: 11
                        }
                        GohuText {
                            width: parent.width*0.35
                            text: root.usage ? String(root.usage[modelData[1]]) : "--"
                            color: modelData[2]
                            font.pixelSize: 12
                            horizontalAlignment: Text.AlignRight
                        }
                    }
                }
                GohuText {
                    width: parent.width
                    text: "HEAP BYTES // UNKNOWN"
                    color: Colors.white
                    font.pixelSize: 12
                }
                GohuText {
                    width: parent.width
                    text: "MANUAL SNAPSHOT // STRUCTURAL COUNTS, NOT RAM OR CPU USAGE"
                    color: Colors.white
                    font.pixelSize: 10
                    wrapMode: Text.Wrap
                }
            }
        }
    }
}
