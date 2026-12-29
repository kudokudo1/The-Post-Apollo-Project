import QtQuick
import "../components"

// Numeric L/R measurements come only from the exact admitted PX9 meter port;
// unsupported or stale media leaves the physical scale cold.
Item {
    id: meter
    objectName: "mediaDeckOpticalStereoMeter"
    required property var housingPalette
    property bool measured: false
    property real leftPeak: 0
    property real rightPeak: 0
    function lit(peak,marks) {
        if (!measured || !Number.isFinite(peak) || peak<=0) return 0;
        const db=20*Math.log10(Math.min(1,peak));
        return db < -48 ? 0 : Math.max(1,Math.round(marks*(db+48)/48));
    }
    Accessible.role: Accessible.Graphic
    Accessible.name: measured ? "Optical left and right level meter" : "Left and right level meter, no exact signal"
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
                    required property int index
                    objectName: "mediaDeckOpticalMeterSegment_"+index
                    readonly property int row: Math.floor(index/2)
                    readonly property bool active: parent.marks-row <= meter.lit(index%2===0?meter.leftPeak:meter.rightPeak,parent.marks)
                    width: Math.max(1,(parent.width-parent.columnSpacing)/2)
                    height: Math.max(1,(parent.height-(parent.marks-1)*parent.rowSpacing)/parent.marks)
                    color: active ? (row===0 ? Colors.red : row<parent.marks*.25 ? Colors.yellow : Colors.green) : "#32242d"
                    radius: .3
                }
            }
        }
    }
}
