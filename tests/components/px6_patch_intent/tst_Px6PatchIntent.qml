import QtQuick
import QtTest
import "../../../widgets/MediaDeckPx6PatchIntent.js" as Intent

TestCase {
    name: "Px6PatchIntent"
    readonly property string source: JSON.stringify(["wire1","optical:line-out","old-source-epoch"])
    readonly property string speaker: JSON.stringify([41,"81","112"])
    function test_noSpeakerWaitAndOneAttemptOnSelection() {
        compare(Intent.key(source,""),"");
        compare(Intent.next("",Intent.key(source,""),""),"");
        const good=Intent.key(source,Intent.speakerReadback("",speaker));
        verify(!!good);
        compare(Intent.next("",good,""),good);
        compare(Intent.next(good,good,""),""); // backend exit cannot loop
        compare(Intent.next(good,good,good),"");
        verify(Intent.usable(good,good,true));
    }
    function test_newSpeakerAndEpochCancelStaleReadiness() {
        const good=Intent.key(source,speaker);
        const nextSpeaker=Intent.key(source,JSON.stringify([41,"81","113"]));
        verify(good!==nextSpeaker);
        compare(Intent.next(good,nextSpeaker,good),""); // wait for old worker exit
        verify(!Intent.usable(nextSpeaker,good,true));   // reject old stdout ready
        compare(Intent.next(good,nextSpeaker,""),nextSpeaker);
        const nextSource=Intent.key(JSON.stringify(["wire1","optical:line-out","new"]),speaker);
        verify(!Intent.usable(nextSource,good,true));
        compare(Intent.next(good,nextSource,good),"");
        compare(Intent.next(good,nextSource,""),nextSource);
    }
    function test_foldNotUnpatch() {
        const last=Intent.speakerReadback(speaker,"");
        compare(last,speaker);
        const good=Intent.key(source,last);
        verify(Intent.usable(good,good,true));
        compare(Intent.key("",last),"");
        verify(!Intent.usable("",good,true)); // real unpatch
    }
}
