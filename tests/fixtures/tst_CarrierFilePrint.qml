import QtQuick
import QtTest
import "../../widgets"
import "../../components"
import "../../components/MediaFormatArtwork.js" as F
Item {
    width:500;height:420
    MediaDeckOpticalSourceCartridge {id:slot;x:100;y:300;width:258;outwardUp:true;seatExposureLimit:130}
    TestCase {
        name:"CarrierFilePrint"
        when:windowShown
        function test_exactSeatedPrint() {
            for (const row of [{name:"Synthetic Alpha.mp3",bytes:1234567},{name:"Synthetic Beta.flac",bytes:9876543},{name:"Synthetic Gamma.wav",bytes:8192}]) {
                const receipt={kind:"library",name:row.name,shelfSource:{bytes:row.bytes},
                    artwork:Qt.resolvedUrl("../../assets/media/"+F.artworkName(F.formatFor(row.name))+".svg")};
                slot.packet={kind:"cd",diameter:195,media:receipt,label:row.name};
                tryVerify(()=>{const print=findChild(slot,"mediaGalleryPrintOwner");return !!print?.item;});
                const print=findChild(slot,"mediaGalleryPrintOwner").item;
                compare(print.fileName,row.name);compare(print.fileSizeBytes,row.bytes);
                compare(print.printMetadata,F.extension(row.name).toUpperCase()+" / "+F.fileSizeLabel(row.bytes));
                slot.packet=null;wait(30);
            }
            slot.packet={kind:"cd",diameter:195,media:{kind:"data-cdr",name:"blank",artwork:Qt.resolvedUrl("../../assets/media/data-cdr-blank.svg")},label:"BLANK"};
            wait(40);verify(!findChild(slot,"mediaGalleryPrintOwner")?.item);
        }
        function test_exactKnownUnknown() {
            compare(F.carrierFilePrint({kind:"library",name:"album/Track.flac",shelfSource:{bytes:42}}).name,"Track.flac");
            compare(F.carrierFilePrint({kind:"library",name:"Track.flac"}).bytes,-1);
            compare(F.carrierFilePrint({kind:"dvd",name:"Synthetic.mp4",video:{fileSizeBytes:8192}}).bytes,8192);
            compare(F.carrierFilePrint({kind:"data-cdr",name:"Blank"}),null);
        }
    }
}
