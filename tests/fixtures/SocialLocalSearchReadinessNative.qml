import QtQuick
import Quickshell
import "widgets/messanger" as Social

// No process or real records. Only presentation against fictional snapshots.
ShellRoot {
    id: h
    function find(item,name) {
        if (item.objectName===name) return item;
        for (const child of item.children || []) {
            const result=find(child,name);
            if (result) return result;
        }
        return null;
    }
    function check(ok,why) { if (!ok) throw Error(why); }
    QtObject {
        id: directory
        property string state: "ready"
        property var saved: ({organizations:[{id:"o1",name:"Fixture company",kind:"company",branches:[]}]})
    }
    QtObject {
        id: portfolios
        property string state: "loading"
        property var saved: ({portfolios:[]})
    }
    QtObject {
        id: structure
        property string state: "ready"
        property var saved: ({units:[]})
    }
    QtObject {
        id: links
        property string state: "ready"
        property var saved: ({links:[]})
    }
    Window {
        width: 520
        height: 740
        visible: true
        Social.IdentityCenterLocalRecordsSearch {
            id: search
            width: parent.width
            directoryStore: directory
            portfolioStore: portfolios
            structureStore: structure
            functionLocationStore: links
            branchLocationStore: links
            reportingStore: links
            socialLinksStore: links
            searchText: "missing"
        }
    }
    Timer {
        interval: 125
        repeat: true
        running: true
        onTriggered: {
            try {
                const count=h.find(search,"localSearchMatchCount");
                const notice=h.find(search,"localSearchCoverage");
                const empty=h.find(search,"localSearchEmpty");
                h.check(count && empty,"missing status widgets");
                switch (phase++) {
                case 0:
                    h.check(count.text.indexOf("PARTIAL")>=0 && notice?.visible && notice.text.indexOf("Portfolios")>=0
                        && empty.text.indexOf("available")>=0,"loading store must not imply complete absence");
                    search.searchText="Fixture"; break;
                case 1:
                    h.check(search.matchCount===1 && count.text.indexOf("PARTIAL")>=0,"available records remain visible");
                    portfolios.state="error"; break;
                case 2:
                    h.check(notice.text.indexOf("unavailable")>=0,"unavailable source reported");
                    search.scope="organizations"; break;
                case 3:
                    h.check(search.matchCount===1 && !notice.visible && count.text.indexOf("PARTIAL")<0,"unrelated failed source does not affect scoped search");
                    search.searchText="missing"; break;
                case 4:
                    h.check(search.matchCount===0 && empty.text.indexOf("No matching local records")>=0,"complete zero-result message remains");
                    search.scope="all"; portfolios.saved={portfolios:[{id:"p1",name:"Missing fixture portfolio",orgIds:[]}]}; portfolios.state="ready"; break;
                case 5:
                    h.check(search.matchCount===1 && !notice.visible && count.text.indexOf("PARTIAL")<0,"ready source updates existing search without refresh action");
                    search.searchText=""; break;
                case 6:
                    h.check(!notice.visible,"cleared search hides coverage message");
                    console.info("SOCIAL_LOCAL_SEARCH_READINESS_NATIVE_PASS"); Qt.exit(0); break;
                }
            } catch (error) {
                console.error("SOCIAL_LOCAL_SEARCH_READINESS_NATIVE_FAIL "+error); Qt.exit(1);
            }
        }
        property int phase: 0
    }
}
