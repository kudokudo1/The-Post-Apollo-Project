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
        function test_source_labels_are_bound_to_exact_carrier_at_compact_and_wide() {
            const parent="Very long original parent folder name with several words";
            const name="Very long exact folder basename no cropped hardware";
            const receipt=Physical.issue("/generated/"+parent+"/"+name,.81,"7:9","7:9:123",
                {identity:"7:9:123",allocation:{state:"ready",bytes:4096},
                 contents:{state:"ready",items:5,folders:2}});
            verify(Physical.valid(receipt));
            loose.physicalCassette=receipt;
            bay.physicalCassette=receipt;
            tryVerify(()=>!!bay.cassetteItem);
            wait(100);
            for(const artwork of [loose,bay.cassetteItem]){
                compare(artwork.filesystemParent,parent);
                compare(artwork.faceTitle,name);
                compare(artwork.filesystemSize,"4.00 KiB ON DISK");
                compare(artwork.faceArtist,"5 ITEMS / 2 FOLDERS");
                const left=findChild(artwork,"mediaCassetteParentInk");
                const right=findChild(artwork,"mediaCassetteTitleInk");
                const size=findChild(artwork,"mediaCassetteSizeInk");
                const count=findChild(artwork,"mediaCassetteMetadataInk");
                verify(left&&right&&size&&count);
                compare(left.text,parent);compare(right.text,name);
                compare(size.text,"4.00 KiB ON DISK");compare(count.text,"5 ITEMS / 2 FOLDERS");
                verify(left.x+left.width<right.x && right.x+right.width<231);
                verify(left.y+left.height<=53 && right.y+right.height<=53);
                verify(left.truncated&&right.truncated,"long names must elide within their own print windows");
                verify(size.y+size.height<=count.y,"size and count use distinct printed rows");
                verify(String(findChild(artwork,"mediaCassetteFrontShell").source).endsWith("folder-apollo-cassette-front.svg"));
            }
            bay.width=195;
            wait(50);
            compare(bay.cassetteItem.faceTitle,name);
            compare(bay.mechanismScale,receipt.scale);
            const unmeasured=Physical.issue(receipt.folder,.81);
            loose.physicalCassette=unmeasured;
            compare(loose.filesystemSize,"SIZE NOT MEASURED");
            bay.physicalCassette=null;
            bay.media={identity:"track",title:"Ordinary playback",artist:"Artist"};
            tryVerify(()=>!bay.cassetteItem.filesystemPrint);
            compare(bay.cassetteItem.faceTitle,"Ordinary playback");
            verify(String(findChild(bay.cassetteItem,"mediaCassetteFrontShell").source).endsWith("mp3-apollo-cassette-front.svg"));
            bay.media=null;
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
        function test_seated_pull_reseats_or_transfers_the_exact_receipt() {
            px7.physicalTape = Physical.issue("/generated/Indigo", .81);
            px7.transferred = false;
            px7.place(px7.seatDepth, 2);
            const token = px7.physicalTape;
            const lip = Qt.point(px7.width / 2, px7.mouthCover + px7.seatedLip / 2);
            const attempts = [];
            const movements = [];
            const commits = [];
            const take = (pointer, origin, cassette) => {
                attempts.push(cassette);
                px7.transferred = true;
                px7.transferGrab = true;
            };
            const move = pointer => movements.push(pointer);
            const finish = commit => commits.push(commit);
            px7.takeAway.connect(take);
            px7.moveAway.connect(move);
            px7.finishAway.connect(finish);
            try {
                px7.pressAt(lip, Qt.LeftButton);
                const tug = Qt.point(lip.x, lip.y + 5);
                px7.moveAt(tug);
                compare(px7.insertion, px7.seatDepth - 5);
                px7.releaseAt(tug, Qt.LeftButton);
                compare(px7.stage, 2);
                compare(px7.insertion, px7.seatDepth);
                compare(attempts.length, 0);

                px7.pressAt(lip, Qt.LeftButton);
                const clear = Qt.point(lip.x, lip.y + px7.seatDepth - px7.catchDepth + px7.catchTolerance + 2);
                px7.moveAt(clear);
                compare(attempts.length, 1);
                verify(attempts[0] === token);
                const parked = Qt.point(clear.x + 24, clear.y + 10);
                px7.moveAt(parked);
                px7.releaseAt(parked, Qt.LeftButton);
                compare(movements.length, 2);
                compare(commits, [true]);
                verify(px7.acceptReturned(token));
                px7.releaseAt(lip, Qt.RightButton);
                compare(px7.stage, 1);
                verify(px7.physicalTape === token);
            } finally {
                px7.takeAway.disconnect(take);
                px7.moveAway.disconnect(move);
                px7.finishAway.disconnect(finish);
            }
        }
    }
}
