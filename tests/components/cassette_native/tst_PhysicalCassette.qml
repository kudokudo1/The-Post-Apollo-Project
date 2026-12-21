import QtQuick
import QtTest
import "../../../components"
import "../../../components/MediaCassettePhysical.js" as Physical
import "../../../widgets"

Item {
    width: 700; height: 240
    MediaDeckPx7Cassette {
        id: px7
        libraryFolder: "/generated/Indigo"
        bayFitScale: .81
    }
    MediaCassetteBay { id: bay; x:300; width:280; height:165 }
    MediaCassettePhysicalFace { id: loose; x:20; y:165 }

    TestCase {
        name: "PhysicalCassette"
        when: windowShown
        function test_exact_immutable_token_and_reel_observation() {
            const tape = Physical.issue("/generated/Indigo", .81);
            const other = Physical.issue(tape.folder,tape.scale);
            verify(Physical.valid(tape));
            verify(tape !== other && tape.id !== other.id);
            compare(tape.width,Physical.front.width*tape.scale);
            compare(tape.height,Physical.front.height*tape.scale);
            verify(Object.isFrozen(tape));

            loose.physicalCassette = tape;
            bay.physicalCassette = tape;
            tryVerify(() => !!bay.cassetteItem);
            compare(bay.cassetteItem.faceIdentity,tape.id);
            compare(bay.cassetteItem.faceTitle,"Indigo");
            compare(loose.faceIdentity,tape.id);
            compare(loose.faceTitle,bay.cassetteItem.faceTitle);
            compare(loose.facePalette,bay.cassetteItem.facePalette);

            bay.media = {identity:"track:two", title:"Song that should not move the label",
                         artist:"artist", playing:true, positionSeconds:1, durationSeconds:5};
            compare(bay.cassetteItem.faceIdentity,tape.id);
            compare(bay.cassetteItem.faceTitle,"Indigo");
            compare(bay.cassetteItem.positionSeconds,1);
            verify(bay.engaged);

            // View/layout can resize while the physical face and its
            // registered posts keep the exact cassette ruler.
            bay.width = 200;
            compare(bay.mechanismScale,tape.scale);
            verify(bay.fitScale < bay.mechanismScale);
            const painted = bay.transportItem.mapToItem(bay,Physical.front.x,Physical.front.y,
                                                       Physical.front.width,Physical.front.height);
            compare(painted.width,tape.width);
            compare(painted.height,tape.height);
            bay.media = null;
            bay.physicalCassette = null;
            compare(bay.mechanismScale,bay.fitScale);
        }
        function test_px7_return_is_the_same_object_not_the_same_folder() {
            px7.pressAt(Qt.point(20,45),Qt.LeftButton);
            const token = px7.physicalTape;
            verify(Physical.valid(token));
            px7.transferred = true;
            const other = Physical.issue(token.folder,token.scale);
            const clone = Object.freeze(Object.assign({},token));
            verify(!px7.acceptReturned(other));
            verify(!px7.acceptReturned(clone));
            px7.bayFitScale = .5;
            compare(px7.tapeWidth,token.width);
            verify(px7.acceptReturned(token));
            verify(px7.physicalTape === token && !px7.transferred);
            compare(px7.stage,2);
        }
    }
}
