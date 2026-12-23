import QtQuick
import QtTest
import "../../../widgets"
import "../../../components/MediaCassettePhysical.js" as Physical

Item {
    id: surface
    width: 340
    height: 170
    MediaDeckOpticalSourceCartridge { id: cartridge; x: 20; y: 50; width: 158 }
    SignalSpy { id: eject; target: cartridge; signalName: "ejectRequested" }
    TestCase {
        name: "OpticalSourceCartridge"
        when: windowShown
        function cleanup() {
            cartridge.packet=null;
            cartridge.outwardUp=false;
            cartridge.seatExposureLimit=0;
            eject.clear();
        }
        function test_exposed_upper_grip() {
            cartridge.width=258;
            cartridge.outwardUp=true;
            cartridge.seatExposureLimit=64;
            for (const d of [100,150,195]) {
                const media=Object.freeze({diameter:d,artwork:Qt.resolvedUrl("../../../assets/media/mp3-apollo-disc.svg")});
                const packet=Object.freeze({kind:"cd",diameter:d,label:"Test disc",media});
                cartridge.packet=packet;
                compare(cartridge.seatedExposure,Math.floor(d*.2));
                const x=cartridge.x+cartridge.width/2;
                const y=cartridge.y+cartridge.openingTop-Math.floor(cartridge.seatedExposure*.3);
                eject.clear();
                mouseClick(surface,x,y,Qt.LeftButton);
                compare(eject.count,0);
                mouseClick(surface,x-d/2+3,y,Qt.RightButton);
                compare(eject.count,0);
                mouseClick(surface,x,y,Qt.RightButton);
                compare(eject.count,1);
                compare(eject.signalArguments[0][0],packet);
            }
            for (const scale of [.50,.72,1.0]) {
                const tape=Physical.issue("/tmp/synthetic",scale);
                const packet=Object.freeze({kind:"tape",media:tape,label:tape.label});
                cartridge.packet=packet;
                compare(cartridge.seatedExposure,Math.floor(tape.height*.2));
                eject.clear();
                mouseClick(surface,cartridge.x+cartridge.width/2,
                    cartridge.y+cartridge.openingTop-Math.floor(cartridge.seatedExposure*.3),Qt.RightButton);
                compare(eject.count,1);
                compare(eject.signalArguments[0][0],packet);
            }
            cartridge.seatExposureLimit=5;
            compare(cartridge.seatedExposure,5);
            cartridge.outwardUp=false;
            compare(cartridge.seatedExposure,0);
            cartridge.packet=null;
            compare(cartridge.seatedExposure,0);
        }
        function test_measured_mouths_data() {
            return [{tag:"compact", slot:158, mini:100, full:150, tape:120.2666667},
                    {tag:"standard", slot:203, mini:130, full:195, tape:188.4535714}];
        }
        function test_measured_mouths(data) {
            cartridge.width=data.slot;
            for (const w of [data.mini,data.full,data.tape]) {
                verify(cartridge.acceptsWidth(w));
                verify(cartridge.aligns(230-w/2,55,w,230,59));
                verify(!cartridge.aligns(230-w/2+20,55,w,230,59));
                verify(!cartridge.aligns(230-w/2,80,w,230,59));
            }
            verify(!cartridge.acceptsWidth(data.slot+1));
        }
        function test_eject_requests_exact_read_only_tape_or_cd() {
            const tape=Physical.issue("/tmp/synthetic",.54);
            const cd=Object.freeze({kind:"data-cdr",identity:"stock:data-cdr",
                ref:"",number:0,artwork:Qt.resolvedUrl("../../../assets/media/data-cdr-blank.svg")});
            for (const media of [cd,tape]) {
                const packet=Object.freeze({kind:media===tape?"tape":"cd",blank:media===cd,
                    label:"Synthetic source",media,diameter:150});
                cartridge.packet=packet;
                eject.clear();
                mouseClick(cartridge,cartridge.width/2,3,Qt.LeftButton);
                compare(eject.count,0);
                mouseClick(cartridge,cartridge.width/2,3,Qt.RightButton);
                compare(eject.count,1);
                compare(eject.signalArguments[0][0],packet);
                compare(eject.signalArguments[0][0].media,media);
            }
            cartridge.packet=null;
            eject.clear();
            mouseClick(cartridge,cartridge.width/2,3,Qt.RightButton);
            compare(eject.count,0);
        }
    }
}
