import QtQuick
import QtTest
import "../../widgets"
import "../../widgets/MediaDeckWrittenCdrPolicy.js" as Written
Item {
    width:500;height:380
    property string stock:Qt.resolvedUrl("../../assets/media/data-cdr-blank.svg")
    readonly property var original:Object.freeze({kind:"data-cdr",identity:"stock:data-cdr",artwork:stock,number:0})
    readonly property string stem:"0123456789abcdef0123456789abcdef"
    readonly property var proof:Object.freeze({kind:"px9-data-cdr-written",blank:{stock_id:"stock:data-cdr",instance:stem},
        uri:"file:///fictional/"+stem+".data-cdr.wav",file_identity:"1:2:8192:4:5",source_identity:"1:3:8192:6:7",
        sha256:("0123456789abcdef").repeat(4),bytes:8192,codec:"pcm_s16le",format:"wav"})
    readonly property var filled:Object.freeze({kind:proof.kind,name:"Synthetic.wav",artwork:stock,identity:proof.file_identity,
        ref:proof.uri,number:0,writtenReceipt:proof})
    MediaDeckRecordedDiscFace {
        id:face;x:20;y:20;width:195;height:195;disc:original;pictureName:"testFace";printName:"takeNumber"
    }
    MediaDeckOpticalSourceCartridge {
        id:slot;x:250;y:300;width:230;outwardUp:true;seatExposureLimit:130
    }
    TestCase {
        name:"WrittenCdrPrint";when:windowShown
        function test_writtenOnly() {
            const art=findChild(face,"testFace"), print=findChild(face,"mediaDeckWrittenCdrPrint");
            tryCompare(art,"status",Image.Ready);
            verify(String(art.source).endsWith("data-cdr-blank.svg"));verify(!print.item);
            face.disc=filled;
            tryVerify(()=>!!print.item);
            verify(String(art.source).endsWith("data-cdr-written.svg"));
            compare(print.item.fileName,"Synthetic.wav");compare(print.item.printMetadata,"WAV / 8.2 KB");
            slot.packet={kind:"cd",diameter:195,media:filled,label:"Synthetic.wav"};
            tryVerify(()=>!!findChild(slot,"mediaDeckWrittenCdrPrint")?.item);
            compare(findChild(slot,"mediaDeckWrittenCdrPrint").item.fileSizeBytes,8192);
            face.disc=Object.assign({},filled,{identity:"other"});
            tryVerify(()=>!print.item);verify(!Written.metadata(face.disc));
            face.disc={kind:"take",artwork:Qt.resolvedUrl("../../assets/media/wav-apollo-disc.svg"),number:12};
            tryVerify(()=>findChild(face,"takeNumber").visible);
            verify(!print.item);verify(findChild(face,"takeNumber").text.indexOf("12")>=0);
        }
    }
}
