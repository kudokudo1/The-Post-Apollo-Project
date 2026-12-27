// TEST ONLY: synthetic bounded states; no shell.qml, production owner or protected data.
import QtQuick
import Quickshell
import "widgets"
import "services/tomograph/ActivityHistory.js" as History
ShellRoot {
    id: host
    property int phase: 0
    property int ticks: 0
    property real closedSequence: 0
    TomographW { id: menu; screen: Quickshell.screens[0] }
    function require(ok,label) {
        if (!ok) { console.error("TOMOGRAPH_FULL_MENU_FAIL "+label); Qt.exit(1); return false }
        console.info("TOMOGRAPH_FULL_MENU_STEP "+label); return true
    }
    function find(item,predicate) {
        if (!item) return null
        if (predicate(item)) return item
        for (const child of (item.children || [])) { const result=find(child,predicate); if(result) return result }
        return null
    }
    function count(item,predicate) {
        if (!item) return 0
        let n=predicate(item)?1:0
        for(const child of (item.children || [])) n+=count(child,predicate)
        return n
    }
    function action(scope,label) {
        const b=find(scope, i => i.label===label && i.visible && typeof i.leftClicked==="function")
        if(!require(!!b,"action "+label)) return false
        b.leftClicked(null); return true
    }
    function mode(label) {
        const b=find(menu.contentItem,i => i.labelText===label && i.visible && typeof i.triggered==="function")
        if(!require(!!b,"mode "+label)) return false
        b.triggered(); return true
    }
    function timeline() { return find(menu.contentItem,i => i.channelIds!==undefined && i.displayedChannels!==undefined && typeof i.stepChannel==="function") }
    function seed() {
        menu.activityBank=History.create()
        menu.historyCount=0
        menu.historySequence=0
        const candidates=[false,0,"NOT_MOUNTED","IDLE","DISABLED","ready","unknown","NOT_CHECKED","NOT_LOADED","starting","UNKNOWN","loading","CHECKING","","READY","idle"]
        for(const id of History.channelIds("ALL")) {
            const v=candidates.find(x=>History.valid(id,x))
            if(v===undefined) return require(false,"missing synthetic value "+id)
            menu.recordActivity(id,v)
        }
        for(let i=0;i<30;i++) menu.recordActivity("snapshotLoading",i%2===0)
        return require(menu.historyCount===193 && menu.historySequence===193,"163 synthetic channels plus 30 transitions")
    }
    Timer {
        interval: 500; running: true; repeat: true
        onTriggered: {
            if(++host.ticks>60) { host.require(false,"timeout phase="+host.phase); return }
            if(!menu.screen) return
            const t=host.timeline()
            switch(host.phase) {
                case 0:
                    if(!host.require(!menu.menuOpen && menu.subjectRows.length===102 && !t,"initial closed/102 subject rows")) return
                    if(!host.seed()) return
                    if(!host.require(menu.toggle() && menu.menuOpen,"dock toggle opens actual Tomograph")) return
                    host.phase=1; return
                case 1: {
                    const list=host.find(menu.contentItem,i=>i.objectName==="neonScrollPaneViewport" && i.visible && i.contentHeight>i.height)
                    if(!list) return
                    if(!host.require(list.height>0 && list.contentHeight>list.height,"native subject scroll overflow")) return
                    list.contentY=list.contentHeight-list.height
                    host.phase=2; return
                }
                case 2: {
                    const list=host.find(menu.contentItem,i=>i.objectName==="neonScrollPaneViewport" && i.visible && i.contentHeight>i.height)
                    if(!host.require(!!list && list.contentY>0,"subject scrolled")) return
                    if(!host.action(menu.contentItem,"Git Control Owner"))return
                    if(!host.require(menu.selectedServiceId==="git-control-reader" && menu.historyFilter==="GIT_CONTROL","subject selection filters Git"))return
                    if(!host.mode("ACTIVITY"))return
                    host.phase=3; return
                }
                case 3:
                    if(!t)return
                    if(!host.require(t.channelIds.length===3 && t.displayedChannels.length===1 && !t.showAllChannels,"selected-only Git three-channel filter"))return
                    if(!host.action(t,">"))return
                    if(!host.require(t.selectedChannel===t.channelIds[1],"native channel selector advances"))return
                    if(!host.action(t,"5 MIN"))return
                    if(!host.require(t.windowMs===300000,"native time range selector"))return
                    if(!host.action(menu.contentItem,"ALL SERVICES"))return
                    host.phase=4;return
                case 4:
                    if(!t)return
                    if(!host.require(menu.historyFilter==="ALL" && t.channelIds.length===163 && t.displayedChannels.length===1,"all-services filter and selected rendering"))return
                    if(!host.action(t,"ALL (163)"))return
                    host.phase=5;return
                case 5: {
                    if(!t)return
                    const g=host.find(t,i=>i.objectName==="neonScrollPaneViewport" && i.visible)
                    if(!g || g.contentHeight<=g.height)return
                    if(!host.require(t.showAllChannels && t.displayedChannels.length===163 && host.count(t,i=>i.modelData!==undefined && i.channel!==undefined)===163,"163 actual graph delegates"))return
                    g.contentY=g.contentHeight-g.height
                    host.phase=6;return
                }
                case 6: {
                    const g=host.find(t,i=>i.objectName==="neonScrollPaneViewport" && i.visible)
                    if(!host.require(!!g && g.contentY>0 && g.contentY>=g.contentHeight-g.height-2,"all-channel native scroll reaches end"))return
                    if(!host.action(menu.contentItem,"LATEST"))return
                    if(!host.require(menu.selectedEvent && menu.selectedEvent.sequence===193,"latest synthetic event selection"))return
                    if(!host.mode("OVERVIEW"))return
                    host.phase=7;return
                }
                case 7:
                    if(!host.require(!t && !menu.historyView,"activity Loader retired on mode switch"))return
                    if(!host.mode("ACTIVITY"))return
                    host.phase=8;return
                case 8:
                    if(!t)return
                    if(!host.require(menu.requestClose(true) && !menu.menuOpen,"explicit managed close"))return
                    host.closedSequence=menu.historySequence;host.phase=9;return
                case 9:
                    if(!host.require(!t && !menu.menuOpen && menu.historySequence===host.closedSequence,"closed activity Loader retired and history retained"))return
                    menu.recordActivity("snapshotLoading",true)
                    if(!host.require(menu.historySequence===host.closedSequence+1,"passive owner report while closed"))return
                    if(!host.require(menu.toggle(),"reopen same dock entry"))return
                    host.phase=10;return
                case 10:
                    if(!t)return
                    if(!host.require(menu.historyCount===194 && t.displayedChannels.length===1 && !t.showAllChannels,"reopen history survives and selected-only surface"))return
                    console.info("TOMOGRAPH_FULL_MENU_PASS")
                    Qt.quit();return
            }
        }
    }
}
