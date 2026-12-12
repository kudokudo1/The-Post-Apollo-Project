import QtQuick
import "../components"

Item {
    id: root
    property var report: null
    property var comparisonRows: []
    property string latestTime: ""
    property string baselineTime: ""
    property bool canSetBaseline: false
    signal baselineRequested()
    signal clearRequested()
    NeonScrollPaneV2 {
        anchors.fill: parent
        contentExtent: body.implicitHeight
        Column {
            id: body
            width: Math.max(0,parent.width-24)
            spacing: 10
            Row {
                width: parent.width
                height: 26
                spacing: 4
                ActionButton {
                    width: (parent.width-4)/2; height: 26
                    label: "SET BASELINE"
                    enabled: root.canSetBaseline
                    acceptedButtons: Qt.LeftButton
                    onLeftClicked: root.baselineRequested()
                }
                ActionButton {
                    width: (parent.width-4)/2; height: 26
                    label: "CLEAR"
                    enabled: root.baselineTime!==""
                    acceptedButtons: Qt.LeftButton
                    onLeftClicked: root.clearRequested()
                }
            }
            GohuText {
                width: parent.width
                text: "BASELINE // "+(root.baselineTime||"NOT SET")
                color: Colors.magenta
                font.pixelSize: 11
                wrapMode: Text.Wrap
            }
            GohuText {
                width: parent.width
                text: !root.report || root.report.status==="no-pair" ? "READ ACCOUNTING, SET BASELINE, THEN READ AGAIN" :
                    root.report.status==="invalid-clock" ? "NEED A LATER VALID READING" :
                    "OBSERVATION WINDOW // "+(root.report.elapsedMs/1000).toFixed(3)+" s"
                color: Colors.cyan
                font.pixelSize: 11
                wrapMode: Text.Wrap
            }
            TomographComparisonReadings {
                width: body.width
                height: implicitHeight
                comparisonRows: root.comparisonRows
                referenceTime: root.baselineTime
                latestTime: root.latestTime
            }
            GohuText {
                width: parent.width
                text: "MANUAL WALL-CLOCK DELTAS // COUNTS AT ATTEMPT AND COMPLETION BOUNDARIES; WORK MAY STRADDLE THE WINDOW. NOT CPU TIME. FORWARD CLOCK JUMPS MAY DISTORT RATES."
                color: Colors.white
                font.pixelSize: 10
                wrapMode: Text.Wrap
            }
        }
    }
}
