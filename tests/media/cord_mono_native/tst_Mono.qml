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
        bank.publishAudioCable("wire",token,"px6:patch-in","src","mono");
        compare(bank.audioSourceFor("px6:patch-in").mode,"mono");
        verify(!bank.unsupportedMonoFor("px6:patch-in"));
        bank.publishAudioCable("wire",token,"px6:patch-in","src","stereo");
        compare(bank.audioSourceFor("px6:patch-in").mode,"stereo");
        bank.publishAudioCable("wire",token,"tray:audio-in","src","mono");
        verify(bank.unsupportedMonoFor("tray:audio-in"));
        compare(bank.audioSourceFor("tray:audio-in"),null);
        bank.publishAudioCable("wire",token,"tray:audio-in","src","stereo");
        compare(bank.audioSourceFor("tray:audio-in").mode,"stereo");
        verify(!bank.unsupportedMonoFor("tray:audio-in"));
        bank.publishAudioCable("wire",token,"src","px7:patch-1","fake");
        compare(bank.audioSourceFor("px7:patch-1"),null);
    }
}
