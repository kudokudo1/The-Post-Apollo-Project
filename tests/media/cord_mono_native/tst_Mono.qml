import QtQuick
import QtTest
import "../../../widgets" as Device

TestCase {
    name: "CordMono"
    Device.MediaDeckVisualPatchRegistry {
        id: bank
        rows: [
            {id:"src",role:"out",audioSignal:"stereo",audioEpoch:"0123456789abcdef0123456789abcdef"},
            {id:"px7:patch-1",role:"in",audioSignal:"stereo"},
            {id:"px6:patch-in",role:"in",audioSignal:"stereo"},
            {id:"tray:audio-in",role:"in",audioSignal:"stereo"}
        ]
    }
    function test_exactModes() {
        const token = ({});
        bank.publishAudioCable("wire",token,"src","px7:patch-1");
        compare(bank.audioSourceFor("px7:patch-1").mode,"stereo");
        bank.publishAudioCable("wire",token,"src","px7:patch-1","mono");
        compare(bank.audioSourceFor("px7:patch-1").mode,"mono");
        compare(bank.audioSourceFor("px7:patch-1").epoch,"0123456789abcdef0123456789abcdef");
        bank.publishAudioCable("wire",{}, "", "");
        compare(bank.audioSourceFor("px7:patch-1").mode,"mono");
        bank.publishAudioCable("wire",token,"","");
        compare(bank.audioSourceFor("px7:patch-1"),null);
        for (const sink of ["px6:patch-in","tray:audio-in"]) {
            bank.publishAudioCable("wire",token,sink,"src","mono");
            verify(bank.unsupportedMonoFor(sink));
            compare(bank.audioSourceFor(sink),null);
            bank.publishAudioCable("wire",token,sink,"src","stereo");
            compare(bank.audioSourceFor(sink).mode,"stereo");
            verify(!bank.unsupportedMonoFor(sink));
        }
        bank.publishAudioCable("wire",token,"src","px7:patch-1","fake");
        compare(bank.audioSourceFor("px7:patch-1"),null);
    }
}
