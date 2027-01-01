import QtQuick
import Quickshell
import "services/system"
import "services/kill" as KillBackend

ShellRoot {
    id: fixture
    readonly property bool armed:Quickshell.env("PA_SUPPORT_NATIVE") === "CI_DISPOSABLE_ONLY"
    readonly property var target:JSON.parse(Quickshell.env("PA_SUPPORT_TARGET")||"null")
    property int phase:0
    property int ticks:0
    property int rawAttempts:0
    function observation() {
        const now=Date.now();
        return {state:"observed",servicePid:target.pid,observedAtMs:now,
            serviceIdentity:{pid:target.pid,startTicks:target.startTicks,comm:target.comm},
            recentTimeouts:2,pendingRequests:1,verifiedOwnerRequests:1,
            apps:[{id:"brave",label:"Brave",requests:1}],
            recovery:{serviceId:"gtk-file-picker",pid:target.pid,startTicks:target.startTicks,
                comm:target.comm,digest:"a".repeat(64),serviceDigest:"b".repeat(64),pendingRequests:1,
                observedAtMs:now}};
    }
    function fail(label){console.error("APP_SUPPORT_GATE_NATIVE_FAIL",label,gate.feedback);Qt.exit(1);}
    function prepare(){return gate.prepare(target.pid,target.startTicks,target.comm,"restart",0);}
    FloatingWindow { implicitWidth:180;implicitHeight:80;visible:fixture.armed }
    TaskSafety {id:safety}
    ProcessControl {id:control}
    QtObject {
        id:guardedControl
        // A broken test must never accidentally execute generic relaunch.
        function identityRestartCommand(pid,birth,name){fixture.rawAttempts++;return [];}
        function identityManagedServiceRestartCommand(receipt){return control.identityManagedServiceRestartCommand(receipt);}
    }
    QtObject {
        id:limits
        property bool applyLoading:false
        property var queuedRequest:null
        signal limitCompleted(var result)
    }
    QtObject { id:presentation;function isFrozen(row){return false;} }
    Timer {id:refresh;interval:5;repeat:false}
    KillBackend.AppControlHubActionGate {
        id:gate
        ownerRows:fixture.target?[fixture.target]:[]
        safetyOwner:safety
        controlOwner:guardedControl
        presentationOwner:presentation
        limitsOwner:limits
        refreshOwner:refresh
    }
    Timer {
        interval:100;repeat:true;running:fixture.armed
        onTriggered:{
            if(++fixture.ticks>120){fixture.fail("timeout");return;}
            if(fixture.phase===0) {
                if(!fixture.target||!safety.requiresDangerUnlock(fixture.target)){fixture.fail("protected GTK identity");return;}
                gate.appSupportObservation=fixture.observation();
                if(fixture.prepare()||gate.pending){fixture.fail("locked restart admitted");return;}
                safety.toggleDangerActionUnlock(fixture.target,"restart");
                if(!fixture.prepare()||!gate.pending?.serviceRecovery||!gate.cancel()
                        ||safety.dangerActionUnlocked(fixture.target,"restart")){fixture.fail("review cancel relock");return;}
                fixture.phase=1;return;
            }
            if(fixture.phase===1) {
                safety.toggleDangerActionUnlock(fixture.target,"restart");
                const incomplete=fixture.observation();delete incomplete.recovery;
                gate.appSupportObservation=incomplete;
                if(fixture.prepare()||gate.pending){fixture.fail("incomplete owner admitted");return;}
                gate.appSupportObservation=fixture.observation();
                if(!fixture.prepare()||!gate.pending?.serviceRecovery||!gate.confirm()){fixture.fail("review confirm");return;}
                fixture.phase=2;return;
            }
            if(fixture.phase===2&&!gate.busy){
                if(gate.pending||fixture.rawAttempts!==0||safety.dangerActionUnlocked(fixture.target,"restart")
                        ||gate.feedback!=="GTK SERVICE RESTARTED // NEW OWNER VERIFIED // NO PENDING REQUESTS"){
                    fixture.fail("exact managed dispatch or one-shot relock");return;
                }
                console.warn("APP_SUPPORT_GATE_NATIVE_PASS actual protected Kill review, cancel, owner refusal, exact managed helper dispatch; raw relaunch excluded");
                Qt.quit();
            }
        }
    }
    Component.onCompleted:if(!armed)Qt.quit()
}
