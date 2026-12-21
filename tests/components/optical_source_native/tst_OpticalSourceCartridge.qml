import QtQuick
import QtTest
import "../../../widgets"
import "../../../components/MediaCassettePhysical.js" as Physical

Item {
    width: 340
    height: 120
    MediaDeckOpticalSourceCartridge { id: cartridge; x: 20; y: 50; width: 158 }
    SignalSpy { id: eject; target: cartridge; signalName: "ejectRequested" }
    TestCase {
        name: "OpticalSourceCartridge"
        when: windowShown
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
