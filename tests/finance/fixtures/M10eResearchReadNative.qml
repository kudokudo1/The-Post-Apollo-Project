import QtQuick
import Quickshell
import "widgets"

ShellRoot {
    id: h
    property int phase: 0
    property int ticks: 0
    readonly property string mode: Quickshell.env("PA_RESEARCH_READ_MODE")
    function find(item,label) {
        if (item && item.visible && item.label === label) return item;
        for (const child of (item?.children || [])) {
            const found = find(child,label);
            if (found) return found;
        }
        return null;
    }
    function check(ok, label) { if (!ok) throw Error(label); }
    Window {
        width: 680
        height: 720
        visible: true
        // The FinanceW Research Candidates host. Mount its existing case
        // editor but do not issue SEC/Crawl or candidate preview requests.
        FinanceResearchEvidenceCandidatePreviewHost {
            id: host
            anchors.fill: parent
            active: true
            reviewOpen: true
        }
    }
    Timer {
        interval: 125
        repeat: true
        running: true
        onTriggered: {
            try {
                if (++h.ticks>100) throw Error("timeout phase "+h.phase);
                if (h.phase===0) {
                    const button=h.find(host,"LOAD CASES");
                    if (!button || !button.available) return;
                    h.check(!host.writerEnabled,"writer remains disconnected");
                    button.leftClicked(null);
                    h.phase++;
                } else if (h.phase===1) {
                    if (host.caseReadState==="loading") return;
                    h.check(!host.writerEnabled,"no writer on readback");
                    if (h.mode==="unsafe") {
                        h.check(host.caseReadState==="failed" && host.editorCaseId==="", "unsafe path refused with empty editor");
                    } else if (h.mode==="absent") {
                        h.check(host.caseReadState==="ready" && host.selectedRevision===0 && host.editorCaseId==="","first-use empty read");
                    } else {
                        h.check(host.caseReadState==="ready" && host.selectedRevision===7 && host.editorCaseId==="synthetic-case", "exact existing synthetic case and revision: "+[host.caseReadState,host.selectedRevision,host.editorCaseId]);
                    }
                    host.active=false;
                    h.phase++;
                } else {
                    h.check(host.caseReadState==="idle" && host.editorCaseId==="" && !host.writerEnabled,"close clears read view, no writer");
                    console.info("M10E_RESEARCH_NATIVE_PASS "+h.mode);
                    Qt.exit(0);
                }
            } catch (error) {
                console.error("M10E_RESEARCH_NATIVE_FAIL "+h.mode+" "+error);
                Qt.exit(1);
            }
        }
    }
}
