import QtQuick
import QtTest
import "../../../widgets"
import "../../../components"
import "../../../components/MediaFormatArtwork.js" as Formats

TestCase {
    name: "OpticalArtwork"
    visible: true
    when: windowShown
    width: 240; height: 280
    Item {
        id: chassis
        width: 240; height: 280
        MediaDeckOpticalSpindle {
            id: bay
            x: 8; y: 30; width: 224; height: 240
            discKind: "cd"
            discArtwork: Component {
                MediaFormatIcon { detailed: true; format: "mp3" }
            }
        }
    }
    function test_seat_and_spin() {
        compare(bay.discRectFor("mini-cd").width / bay.discRectFor("cd").width, 80/120)
        compare(bay.centerHoleDiameter / bay.fullDiameter, 15/120)
        compare(bay.discRectFor("dvd").width,bay.fullDiameter)
        compare(bay.discRectFor("blu-ray").width,bay.fullDiameter)
        compare(bay.discRectFor("minidisc").width,0)
        const plane = findChild(bay,"mediaDeckOpticalArtworkPlane")
        verify(plane !== null)
        tryCompare(plane,"status",Loader.Ready)
        tryCompare(plane.item,"status",Image.Ready)
        const hub = findChild(bay,"mediaDeckOpticalCenterSpindle")
        verify(hub !== null)
        bay.motorOnscreen = true
        bay.motorSeatKey = "optical fixture disc"
        wait(60)
        compare(bay.motorSpeed,0)
        compare(bay.spinPhase,0)
        bay.motorMode = "play"
        tryVerify(function() { return bay.motorSpeed > 50 && bay.motorSpeed < bay.runningSpeed })
        tryCompare(bay,"motorSpeed",bay.runningSpeed,1400)
        compare(plane.rotation,bay.displayedAngle)
        compare(hub.rotation,plane.rotation)

        bay.motorMode = "pause"
        const briefPhase = bay.spinPhase
        wait(150)
        compare(bay.motorSpeed,bay.runningSpeed)
        verify(bay.spinPhase !== briefPhase)
        bay.motorMode = "play"
        compare(bay.motorSpeed,bay.runningSpeed)

        bay.motorMode = "pause"
        tryCompare(bay,"motorSpeed",0,1500)
        const pausedPhase = bay.spinPhase
        wait(100)
        compare(bay.spinPhase,pausedPhase)
        bay.motorMode = "play"
        tryVerify(function() { return bay.motorSpeed > 50 && bay.motorSpeed < bay.runningSpeed })
        tryCompare(bay,"motorSpeed",bay.runningSpeed,1400)

        const stopPhase = bay.spinPhase
        bay.motorMode = "stop"
        compare(bay.spinPhase,stopPhase) // No transport-edge pose reset.
        tryCompare(bay,"motorSpeed",0,750)
        // A 250 ms brake cannot complete one whole revolution at this speed.
        const arc=(bay.spinPhase-stopPhase+360)%360
        verify(arc>20 && arc<330)
        const stoppedPhase=bay.spinPhase
        wait(100)
        compare(bay.spinPhase,stoppedPhase)

        bay.motorMode = "play"
        tryVerify(function() { return bay.motorSpeed > 100 })
        const ejectedPhase=bay.spinPhase
        bay.motorMode = "eject"
        compare(bay.motorSpeed,0)
        compare(bay.spinPhase,ejectedPhase)
        bay.motorSeatKey = ""
        compare(bay.motorSpeed,0)
        wait(100)
        compare(bay.spinPhase,ejectedPhase)
        bay.discKind = ""
        tryCompare(plane,"status",Loader.Null)
        bay.motorMode = "stop"
        bay.discKind = "dvd"
        bay.motorSeatKey = "new disc"
        compare(bay.motorSpeed,0)
        compare(bay.spinPhase,0)
    }
}
