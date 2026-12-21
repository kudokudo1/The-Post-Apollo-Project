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
        function test_flat_pane_fills_its_slot_without_stretching_the_mechanism() {
            bay.width = 280;
            bay.height = 165;
            bay.rearEdgeY = 9;
            bay.flatPane = true;
            bay.flatPaneWidth = 370;
            const face = bay.doorItem.lidFace;
            compare(bay.fitScale, 1);
            compare(face.width, 370);
            verify(bay.doorItem.paneAperture.width > 340);
            verify(bay.doorItem.paneAperture.width < face.width);
            verify(bay.doorItem.panePaintItem.visible);
            const hinge = face.mapToItem(bay, face.width / 2, 0);
            verify(bay.toggleLid());
            tryCompare(bay, "lidAngle", 112);
            verify(!bay.doorItem.panePaintItem.visible);
            const raisedHinge = face.mapToItem(bay, face.width / 2, 0);
            fuzzyCompare(raisedHinge.x, hinge.x, 0.1);
            fuzzyCompare(raisedHinge.y, hinge.y, 0.1);
            verify(bay.toggleLid());
            tryCompare(bay, "lidClosed", true);
            bay.flatPane = false;
            bay.flatPaneWidth = 0;
            bay.rearEdgeY = -1;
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
        function test_outward_lid_at_two_sizes() {
            for (const dimensions of [[280,165], [232,122]]) {
                bay.width = dimensions[0]
                bay.height = dimensions[1]
                const face = bay.doorItem.lidFace
                function freeEdgeWidth() {
                    return face.mapToItem(bay, face.width, face.height).x
                         - face.mapToItem(bay, 0, face.height).x
                }
                const closedWidth = freeEdgeWidth()
                verify(bay.toggleLid())
                tryVerify(function() { return bay.lidAngle > 15 && bay.lidAngle < 95 })
                verify(freeEdgeWidth() > closedWidth + 0.5, "Free edge expands toward the viewer during opening")
                tryCompare(bay, "lidAngle", 112)
                verify(face.mapToItem(bay, face.width/2, face.height).y
                    < face.mapToItem(bay, face.width/2, 0).y)
                verify(bay.toggleLid())
                tryCompare(bay, "lidClosed", true)
            }
            bay.width = 280
            bay.height = 165
        }
        function test_load_play_pause_and_release() {
            verify(bay.toggleLid())
            tryCompare(bay, "lidAngle", 112)
            bay.media = {identity:"test",title:"Song",positionSeconds:25,durationSeconds:100,playing:false}
            tryVerify(function() { return bay.cassetteItem !== null })
            verify(bay.cassetteItem.frontOn)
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
