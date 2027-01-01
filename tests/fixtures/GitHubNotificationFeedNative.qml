import QtQuick
import QtTest
import Quickshell
import qs.services.notifications
import "widgets/notifications"
ShellRoot {
    id:h
    property string phase:Quickshell.env("PA_FEED_PHASE")||"write"
    property int step:0
    property int ticks:0
    TestEvent{id:pointer}
    GitHubFeedNotificationProducer{id:feed}
    NotificationsHubW{id:hub;screen:Quickshell.screens[0];menuOpen:true;githubFeedOwner:feed}
    function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children||[]){const x=find(c,n);if(x)return x}return null}
    function fail(message){console.error("GITHUB_FEED_NATIVE_FAIL",step,message);Qt.exit(1)}
    function entries(){const out=[];const m=NotificationsService.notifications;for(let i=0;i<m.count;i++){const e=m.get(i);if(e.sourceId==="github")out.push(e)}return out}
    function click(i){return !!i&&i.visible&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    Timer {interval:200;repeat:true;running:true;onTriggered:{
        if(++h.ticks>150){h.fail("timeout");return}
        const s=NotificationsService;if(!s.historyReady||!s.policyReady)return
        const toggle=h.find(hub.contentItem,"reportAutomatic_github")
        if(!toggle)return
        if(h.phase==="read"){
            if(s.githubFeedEnabled||feed.admitted||h.entries().length!==1||s.githubFeedReceipt.seen["42:123"]!=="2027-01-01T12:00:00Z"){h.fail("cold exact receipt and disabled provider");return}
            if(s.githubFeedDestination(h.entries()[0].id)!=="https://github.com/fixture/repo/issues/8"){h.fail("cold exact destination");return}
            console.info("GITHUB_FEED_NATIVE_PASS read");Qt.quit();return
        }
        if(h.step===0){
            if(s.githubFeedEnabled||feed.admitted||h.entries().length){h.fail("default off");return}
            if(!h.click(toggle)||!s.githubFeedEnabled){h.fail("settings opt in pointer");return}
            h.step++;return
        }
        if(h.step===1){
            if(h.entries().length!==1){if(feed.manualStatus.startsWith("UNAVAILABLE")||feed.manualStatus.startsWith("AUTH"))h.fail(feed.manualStatus);return}
            const e=h.entries()[0],r=s.githubFeedReceipt
            if(e.title!=="Actual fixture issue"||s.githubFeedDestination(e.id)!=="https://github.com/fixture/repo/issues/8"||r.account!=="42"||r.modified!=="Thu, 25 Oct 2012 15:16:27 GMT"||r.nextAt<Date.now()+55000){h.fail("exact native stored result and cadence");return}
            // Re-deliver same typed provider observation: no second popup/history.
            const response={status:"READY",account:"42",modified:r.modified,seconds:60,items:[{thread:"123",updated:"2027-01-01T12:00:00Z",repository:"fixture/repo",title:"Actual fixture issue",kind:"Issue",number:8,reason:"mention"}]}
            if(!s.acceptGitHubFeed(response)||h.entries().length!==1||!h.click(toggle)||s.githubFeedEnabled||feed.admitted||feed.manualReport()){h.fail("dedup and explicit disable");return}
            h.step++;return
        }
        if(h.step===2&&s.policyStatus==="saved"&&s.historyStatus==="saved"){console.info("GITHUB_FEED_NATIVE_PASS write");Qt.quit()}
    }}
}
