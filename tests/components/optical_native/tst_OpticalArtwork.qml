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
        const rotor = findChild(bay,"mediaDeckOpticalRotor")
        verify(rotor !== null)
        compare(plane.parent,rotor)
        compare(hub.parent,rotor)
        compare(bay.runningSpeed,3960)
        bay.motorOnscreen = true
        bay.motorSeatKey = "optical fixture disc"
        wait(60)
        compare(bay.motorSpeed,0)
        compare(bay.spinPhase,0)
        bay.motorMode = "play"
        wait(350)
        verify(bay.motorSpeed > 0 && bay.motorSpeed < bay.runningSpeed * .15)
        wait(500)
        verify(bay.motorSpeed < bay.runningSpeed * .4)
        wait(400)
        verify(bay.motorSpeed < bay.runningSpeed)
        tryCompare(bay,"motorSpeed",bay.runningSpeed,3200)
        compare(rotor.transform[0].angle,bay.displayedAngle)
        compare(plane.rotation,0)
        compare(hub.rotation,0)
        const steadyPhase = bay.spinPhase
        tryVerify(function() { return bay.spinPhase - steadyPhase > 1080 })
        compare(bay.motorSpeed,bay.runningSpeed)
        bay.motorOnscreen = false
        const hiddenPhase = bay.spinPhase
        wait(100)
        compare(bay.spinPhase,hiddenPhase)
        compare(bay.motorSpeed,bay.runningSpeed)
        bay.motorOnscreen = true
        tryVerify(function() { return bay.spinPhase > hiddenPhase })
        compare(bay.motorSpeed,bay.runningSpeed)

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
        tryCompare(bay,"motorSpeed",bay.runningSpeed,3200)

        const stopPhase = bay.spinPhase
        bay.motorMode = "stop"
        compare(bay.spinPhase,stopPhase) // No transport-edge pose reset.
        tryCompare(bay,"motorSpeed",0,750)
        verify(bay.spinPhase !== stopPhase)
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
