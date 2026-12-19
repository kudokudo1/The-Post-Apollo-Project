import QtQuick
import QtTest
import "../../../components" as Components

Item {
    width: 400; height: 300
    Components.MediaCassetteBay {
        id: bay
        width: 280; height: 165
        x: 60; y: 80
    }
    TestCase {
        name: "MediaCassetteBay"
        when: windowShown

        function init() {
            bay.media = null
            bay.lidOpen = false
            tryCompare(bay, "lidClosed", true)
        }
        function test_empty_hinge_and_geometry() {
            verify(!bay.loaded)
            verify(!bay.cassetteItem)
            compare(bay.transportItem.reelCenters[0], 79)
            compare(bay.transportItem.reelCenters[1], 181)
            compare(bay.transportItem.reelY, 72)
            const face = bay.doorItem.lidFace
            const closedHinge = face.mapToItem(bay, face.width/2, 0)
            const closedFront = face.mapToItem(bay, face.width/2, face.height)
            verify(bay.toggleLid())
            tryCompare(bay, "lidAngle", 112)
            const openHinge = face.mapToItem(bay, face.width/2, 0)
            const openFront = face.mapToItem(bay, face.width/2, face.height)
            fuzzyCompare(openHinge.x, closedHinge.x, 0.1)
            fuzzyCompare(openHinge.y, closedHinge.y, 0.1)
            verify(openFront.y < closedFront.y)
            verify(openFront.y < openHinge.y)
            verify(bay.toggleLid())
            tryCompare(bay, "lidClosed", true)
        }
        function test_load_play_pause_and_release() {
            verify(bay.toggleLid())
            tryCompare(bay, "lidAngle", 112)
            bay.media = {identity:"test",title:"Song",positionSeconds:25,durationSeconds:100,playing:false}
            tryVerify(function() { return bay.cassetteItem !== null })
            compare(bay.cassetteItem.progress, 0.25)
            verify(!bay.engaged)
            bay.media = Object.assign({}, bay.media, {playing:true})
            verify(!bay.lidOpen)
            verify(!bay.toggleLid())
            tryCompare(bay, "lidClosed", true)
            verify(bay.engaged)
            verify(bay.cassetteItem.rotating)
            bay.media = Object.assign({}, bay.media, {playing:false})
            verify(!bay.engaged)
            verify(!bay.cassetteItem.rotating)
            verify(bay.toggleLid())
            bay.media = null
            tryVerify(function() { return bay.cassetteItem === null })
        }
    }
}
