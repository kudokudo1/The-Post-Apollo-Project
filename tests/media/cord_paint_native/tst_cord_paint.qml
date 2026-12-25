import QtQuick
import QtTest
import "../../../widgets"

Item {
    width: 600; height: 500
    property int shift: 0
    property real clipOffset: 0
    property bool unrelated: false
    property int paintCount: 0
    Repeater {
        id: cords
        model: 14
        MediaDeckRubberLead {
            required property int index
            x: 30+shift; y: index*22+15
            width: 160; height: 21
            run: "M 8 10 C 24 10 45 15 80 10 C 110 5 135 10 152 10"
            startGrip: ({front:Qt.point(x+1+clipOffset,y+10),axis:Qt.point(1,0),
                span:10,length:14,depth:13,scale:1,unrelated:parent.unrelated})
            endGrip: ({front:Qt.point(x+154,y+10),axis:Qt.point(-1,0),span:10,length:14,depth:13,scale:1})
            extraPaintSolids: [{face:Qt.rect(390+shift,3,12,10),corner:1}]
            onPainted: parent.paintCount++
        }
    }
    TestCase {
        name: "CordPaintLocalInvalidation"; when: windowShown
        function test_rigidTranslationAndActualClip() {
            tryVerify(()=>paintCount>=14,5000)
            wait(100)
            const start=paintCount
            for(let i=1;i<=8;i++) {shift=i*3; unrelated=!unrelated; wait(30)}
            wait(100)
            compare(paintCount,start,"Rigid translation and unrelated metadata do not dirty cord textures")
            clipOffset=2
            tryVerify(()=>paintCount>=start+14,5000)
            wait(100)
            const edited=paintCount
            compare(edited,start+14,"Each actual new mouth clip repaints once")
            shift=0; wait(100)
            compare(paintCount,edited,"Returning to old position leaves precise local clips unchanged")
            console.info("CORD_PAINT_LOCAL_PASS",start,edited)
        }
    }
}
