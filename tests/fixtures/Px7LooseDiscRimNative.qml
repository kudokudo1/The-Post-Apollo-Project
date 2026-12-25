import QtQuick
import Quickshell
import "widgets"
ShellRoot {
    id: test
    MediaDeckEjectedTakeDisc { id: lower; output: Quickshell.screens[0] }
    MediaDeckEjectedTakeDisc { id: upper; output: Quickshell.screens[0] }
    property int phase: 0
    Timer {
        interval: 250; repeat: true; running: true
        onTriggered: {
            if (test.phase===0) {
                lower.resumeDesktopTake(Object.freeze({kind:"data-cdr",identity:"lower",diameter:220,artwork:Qt.resolvedUrl("assets/media/data-cdr-blank.svg")}),Qt.point(300,300),lower.output)
            } else if (test.phase===4) {
                upper.resumeDesktopTake(Object.freeze({kind:"px7-ogg-example",identity:"upper",diameter:160,artwork:Qt.resolvedUrl("assets/media/ogg-apollo-disc.svg")}),Qt.point(330,330),upper.output)
            } else if (test.phase>=8) {
                if (test.phase===8) console.info("PX7_RIM_READY")
                console.info("PX7_RIM_STATE",JSON.stringify({lower:lower.parkedRect,upper:upper.parkedRect,turn:upper.looseFaceAngle,identity:upper.disc?.identity}))
            }
            test.phase++
        }
    }
}
