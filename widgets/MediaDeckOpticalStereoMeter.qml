import QtQuick
import "../components"

// Stereo amplitude is not owned by PX9 yet. Cold graded marks represent
// the physical L/R scale only; deliberately no active channels or values.
Item {
    id: meter
    objectName: "mediaDeckOpticalStereoMeter"
    required property var housingPalette
    readonly property bool measured: false
    Accessible.role: Accessible.Graphic
    Accessible.name: "Left and right level meter, unassigned"
    GohuText {
        anchors.top: parent.top
        width: parent.width; height: 7
        text: "L R"
        font.pixelSize: 7
        color: Qt.alpha(Colors.cyan,.60)
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }
    Item {
        id: pocket
        x:0; y:7; width: parent.width; height: Math.max(0,parent.height-y)
        Rectangle { anchors.fill: parent; color: Colors.dark }
        MediaDeckScreenBevel {
            anchors.fill: parent
            housingPalette: meter.housingPalette
            balancedSidewalls: true
            inner: 2
        }
        MediaDeckSidecarScreenGlass {
            anchors.fill: parent
            anchors.margins: 2
            lit: false
        }
        Grid {
            anchors.fill: parent
            anchors.margins: 3
            columns: 2
            rowSpacing: 1
            columnSpacing: 2
            readonly property int marks: Math.max(1,Math.floor((height+rowSpacing)/3))
            Repeater {
                model: parent.marks*2
                Rectangle {
                    width: Math.max(1,(parent.width-parent.columnSpacing)/2)
                    height: Math.max(1,(parent.height-(parent.marks-1)*parent.rowSpacing)/parent.marks)
                    color: "#32242d"
                    radius: .3
                }
            }
        }
    }
}
