import QtQuick
import Quickshell
import "widgets"
import "services/knowledge" as Knowledge
import "services/knowledge/SourceReference.js" as Reference

ShellRoot {
    id: witness
    property int phase:0
    property int ticks:0
    readonly property bool baseline: Quickshell.env("PA_PROJECTOR_COLD_BASELINE")==="1"
    property var keptReader:null
    property var keptAtlas:null
    ProjectorW { id: projector; screen:Quickshell.screens[0] }
    function require(ok,why) { if (!ok) throw Error(why); }
    function find(item,name) {
        if (!item) return null;
        if (item.objectName===name) return item;
        for (const child of item.children??[]) {
            const result=find(child,name); if (result) return result;
        }
        return null;
    }
    function count(item) {
        if (!item) return 0;
        let result=1;
        for (const child of item.children??[]) result+=count(child);
        return result;
    }
    Component.onCompleted: {
        console.warn("PROJECTOR_COLD_CONSTRUCTED",count(projector.contentItem),
            !!find(projector.contentItem,"prismSoulReader"),!!find(projector.contentItem,"prismAtlas"));
    }
    Timer {
        interval:100; repeat:true; running:true
        onTriggered: try {
            require(++witness.ticks<=120,"timeout phase "+witness.phase);
            if (!projector.screen) return;
            const creator=find(projector.contentItem,"prismSoulReader");
            const atlas=find(projector.contentItem,"prismAtlas");
            switch(witness.phase) {
            case 0:
                if (witness.baseline) {
                    require(!!creator && !!atlas,"baseline must witness eager reader construction");
                    console.warn("PROJECTOR_COLD_BASELINE_PASS"); Qt.quit(); return;
                }
                require(!creator && !atlas && !projector.menuOpen,"cold closed overview has no reader");
                require(!projector.openKnowledgeReference("invalid reference") && !projector.menuOpen,
                    "invalid locator must not construct reader or open shell");
                projector.menuOpen=true; witness.phase++; break;
            case 1:
                require(!creator && !atlas && projector.helpPage==="overview","open overview remains cheap");
                // Exact reference on a genuinely cold reader path. Private
                // HOME contains no real snapshot; admission must still use
                // the original verified reader request lifecycle.
                const ref=Reference.encode("Meta-Apollo-Logos-Syntagma/fixture.md","a".repeat(40),"b".repeat(40),1);
                require(projector.openKnowledgeReference(ref),"first cold reference goes through real reader");
                witness.phase++; break;
            case 2:
                require(!!creator && !!atlas && projector.helpPage==="prism","reference mounts real content and page");
                if (Knowledge.KnowledgeExecution.busy) return;
                witness.keptReader=creator; witness.keptAtlas=atlas;
                projector.selectHelpPage("soul");
                witness.phase++; break;
            case 3:
                require(creator===witness.keptReader && creator.visible,"Creator Soul uses same retained reader");
                creator.selectSubject("artifact");
                projector.menuOpen=false;
                witness.phase++; break;
            case 4:
                require(creator===witness.keptReader && !creator.visible,"close hides reader without losing ownership");
                projector.menuOpen=true; witness.phase++; break;
            case 5:
                require(creator===witness.keptReader && creator.visible && creator.subjectId==="artifact",
                    "reopen resumes exact reader position/state");
                projector.selectHelpPage("prism"); projector.selectPrismHelpPage("atlas"); witness.phase++; break;
            case 6:
                require(atlas===witness.keptAtlas && atlas.visible,"Atlas mounts same reader graph");
                projector.selectHelpPage("overview"); witness.phase++; break;
            case 7:
                require(!creator.visible && !atlas.visible && creator===witness.keptReader,
                    "mode change keeps reader memory without paint");
                console.warn("PROJECTOR_COLD_READER_NATIVE_PASS"); Qt.quit(); return;
            }
        } catch(e) { console.error("PROJECTOR_COLD_READER_NATIVE_FAIL",e); Qt.exit(1); }
    }
}
