import QtQuick
import QtTest
import "../../../widgets"
import "../../../components"
import "../../../components/MediaFormatArtwork.js" as Formats

TestCase {
    name: "OpticalArtwork"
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
        bay.spinning = true
        tryVerify(function() { return bay.spinPhase > 0 })
        compare(plane.rotation,bay.displayedAngle)
        bay.spinning = false
        const frozen = bay.spinPhase
        wait(100)
        compare(bay.spinPhase,frozen)
        bay.spinning = true
        tryVerify(function() { return bay.spinPhase !== frozen })
        bay.spinning = false
    }
}
