import QtQuick
import Quickshell
import "widgets"

ShellRoot {
    id: root
    readonly property var exact: Object.freeze({kind:"take",ref:"file:///fixture-take.wav",
        identity:"1:2:3:4:5",diameter:130})
    readonly property var output: ({name:"DP-PRIVATE",width:800,height:600})
    readonly property var row: ({id:"saved-before",state:"ready",receipt:{kind:"take",uri:root.exact.ref,
        identity:root.exact.identity},pose:{output:root.output.name,screenWidth:800,screenHeight:600,x:100,y:90},size:130})
    QtObject {
        id: loose
        property var disc: root.exact
        property var parkedOutput: root.output
        property rect parkedRect: Qt.rect(100,90,130,130)
        property bool workingMode: true
        property bool portableGrabActive: false
        property bool desktopSaveIdle: true
        property bool desktopSaveHeld: false
        function retireExact(media) {
            if (media!==disc) return false;
            disc=null;
            return true;
        }
    }
    QtObject {
        id: fakeStore
        property bool busy:false
        property int writes:0
        property var submitted:null
        signal finished(int ticket,string operation,var result)
        function saveTake(uri,identity,pose,size) {
            if (busy) return 0;
            writes++;busy=true;
            submitted={id:"saved-after",state:"ready",receipt:{kind:"take",uri,identity},pose,size};
            return 41;
        }
        function loadSaved(displays) { return 0; }
    }
    MediaDeckDesktopMediaOwner {
        id: owner
        store:fakeStore
        displays:[] // no production or compositor surface
        looseSources:[loose]
        looseTakes:loose.disc ? [loose.disc] : []
    }
    function check(ok,message) { if (!ok) throw Error(message); }
    Timer {
        running:true; repeat:true; interval:50
        property int phase:0
        property int ticks:0
        onTriggered: try {
            root.check(++ticks<50,"bounded test");
            if (phase===0) {
                owner.startupDone=true;
                owner.drop={row:root.row,plan:{media:root.exact,finish:ok=>root.check(ok,"confirmed resume")}};
                owner.finishDrop(true);
                root.check(owner.durableMedia.has(root.exact),"exact marker after confirmed resume");
                phase++;
            } else if (phase===1) {
                root.check(fakeStore.writes===0,"no auto-save while active");
                loose.portableGrabActive=true;
                loose.desktopSaveIdle=false;
                loose.workingMode=false;
                phase++;
            } else if (phase===2) {
                root.check(fakeStore.writes===0,"actual source Connections wait through held grab");
                loose.portableGrabActive=false;
                loose.desktopSaveIdle=true;
                phase++;
            } else if (phase===3 && owner.pending) {
                root.check(fakeStore.writes===1 && loose.desktopSaveHeld && owner.pending.automatic,"existing writer used once");
                root.check(loose.disc===root.exact,"source retained before durable receipt");
                fakeStore.busy=false;
                fakeStore.finished(41,"save",{state:"saved",id:"saved-after"});
                root.check(!!owner.pending?.reconcile && loose.disc===root.exact,"worker ack alone cannot retire source");
                owner.restoreTicket=42;
                fakeStore.finished(42,"restore",{state:"restored",items:[fakeStore.submitted]});
                root.check(!owner.pending && !loose.disc && owner.rows.length===1
                    && !owner.durableMedia.has(root.exact),"exact readback retires and clears marker");
                loose.disc=Object.freeze(Object.assign({},root.exact));
                phase++;
            } else if (phase===4) {
                root.check(fakeStore.writes===1 && !!loose.disc,"new object with same path has no automatic durable lease");
                console.info("DESKTOP_MEDIA_AUTO_PARK_NATIVE_PASS");
                Qt.quit();
            }
        } catch(error) { console.error("DESKTOP_MEDIA_AUTO_PARK_NATIVE_FAIL",error); Qt.exit(1); }
    }
}
