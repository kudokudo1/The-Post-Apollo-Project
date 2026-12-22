import QtQuick
import QtTest
import "../../../components" as Components
import "../../../components/MediaCassettePhysical.js" as Physical

Item {
    width: 400; height: 300
    Components.MediaCassetteBay {
        id: bay
        width: 280; height: 165
        x: 60; y: 80
    }
    Components.MediaCassetteBay {
        id: otherBay
        visible: false
        x: bay.x + bay.width + 16
        y: bay.y
        width: bay.width; height: bay.height
        flatPane: true; squarePane: true
        rearEdgeY: bay.rearEdgeY
        flatPaneWidth: bay.flatPaneWidth
        squareCoverSeal: surround.seal
    }
    Components.MediaCassetteFixedSurround {
        id: surround
        visible: false
        x: 30; y: 30; width: 700; height: 270
        leftCover: bay.closedCoverReference
        rightCover: otherBay.closedCoverReference
        plastic: bay.plastic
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

        function test_square_doors_ignore_tape_size() {
            bay.flatPane = true;
            bay.squarePane = true;
            bay.rearEdgeY = 14;
            for (const size of [[182,121],[246,158]]) {
                bay.width = size[0]; bay.height = size[1];
                bay.flatPaneWidth = bay.width;
                bay.squareCoverSeal = surround.seal;
                const face = bay.doorItem.lidFace;
                const otherFace = otherBay.doorItem.lidFace;
                const stationary = bay.closedCoverReference.mapToItem(bay,0,0);
                const opening = surround.leftOpening;
                const width = face.width, height = face.height;
                const small = Physical.issue("/synthetic-small",bay.fitScale*0.8);
                const large = Physical.issue("/synthetic-large",bay.fitScale);
                bay.physicalCassette = small;
                otherBay.physicalCassette = large;
                compare(bay.mechanismScale,small.scale);
                compare(otherBay.mechanismScale,large.scale);
                compare(bay.physicalCassette,small);
                compare(bay.lidScale,otherBay.lidScale);
                compare(face.width,width); compare(face.height,height);
                compare(face.width,otherFace.width); compare(face.height,otherFace.height);
                compare(surround.leftOpening,opening);
                fuzzyCompare(surround.leftOpening.bottom,surround.rightOpening.bottom,0.01);
                verify(surround.dividerWidth > 0);
                bay.panePresentingScreen = true;
                verify(bay.doorItem.panePresentingScreen);
                verify(!otherBay.doorItem.panePresentingScreen);
                compare(surround.leftOpening,opening);
                bay.panePresentingScreen = false;
                verify(bay.toggleLid());
                tryCompare(bay,"lidAngle",112);
                compare(otherBay.lidAngle,0);
                compare(surround.leftOpening,opening);
                compare(bay.closedCoverReference.mapToItem(bay,0,0),stationary);
                verify(bay.toggleLid());
                tryCompare(bay,"lidAngle",0);
                bay.physicalCassette = null;
                otherBay.physicalCassette = null;
            }
            bay.width = 280; bay.height = 165;
            bay.flatPane = false; bay.squarePane = false; bay.rearEdgeY = -1;
        }

        function test_square_panes_cover_the_two_openings_without_moving_the_divider() {
            tryCompare(bay, "lidAngle", 0);
            bay.flatPane = true;
            bay.squarePane = true;
            bay.rearEdgeY = 14;
            for (const size of [[182,121], [246,158]]) {
                bay.width = size[0];
                bay.height = size[1];
                bay.flatPaneWidth = size[0];
                bay.squareCoverSeal = surround.seal;
                const web = surround.dividerWidth;
                verify(web > 0);
                for (const [unit, cut] of [[bay,surround.leftOpening],
                                           [otherBay,surround.rightOpening]]) {
                    const door = unit.doorItem;
                    const paint = door.paintedCap;
                    const first = door.lidFace.mapToItem(surround,paint.x,paint.y);
                    const last = door.lidFace.mapToItem(surround,paint.x+paint.width,paint.y+paint.height);
                    fuzzyCompare(first.x,cut.x,0.01);
                    fuzzyCompare(first.y,cut.y,0.01);
                    fuzzyCompare(last.x,cut.x+cut.width,0.01);
                    fuzzyCompare(last.y,cut.y+cut.height,0.01);
                    compare(door.panePaintItem.clip,true);
                    compare(door.paneAperture,door.smokedInsert);
                    verify(door.paneAperture.width > door.originalPaneAperture.width);
                    verify(door.paneAperture.height > door.originalPaneAperture.height);
                    fuzzyCompare(unit.closedPaneReference.width,door.originalPaneAperture.width,0.01);
                }
                verify(bay.toggleLid());
                tryCompare(bay,"lidAngle",112);
                compare(surround.dividerWidth,web);
                compare(bay.closedPaneDisplay,null);
                compare(otherBay.lidAngle,0);
                verify(bay.toggleLid());
                tryCompare(bay,"lidAngle",0);
            }
            bay.width = 280; bay.height = 165;
            bay.flatPane = false; bay.squarePane = false; bay.rearEdgeY = -1;
            bay.flatPaneWidth = 0; bay.squareCoverSeal = 0;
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
