import QtQuick
import QtQuick.Window
import Quickshell
import "widgets/hypervoice" as Audio

ShellRoot {
    id: fixture
    property int requests: 0
    property var leaseA: Object.freeze({id:"A"})
    property var leaseB: Object.freeze({id:"B"})
    Window {
        width: 440; height: 200; visible: true
        Audio.CherryAudioModeControls {
            id: controls
            width: parent.width
            onActionRequested: (lease, mode, action) => { fixture.requests++; }
        }
    }
    function check(ok, name) { if (!ok) throw Error(name); }
    Timer {
        interval: 100; running: true; repeat: false
        onTriggered: {
            try {
                check(!controls.request("START",null,"TALK"),"null held");
                controls.viewLease=leaseA;
                controls.controlSnapshot={lease:leaseA,mode:"TALK",verified:true,status:"READY",allowed:["START"]};
                check(controls.request("START",leaseA,"TALK") && requests===1,"explicit TALK");
                check(!controls.request("READ",leaseA,"TALK"),"wrong mode");
                controls.mode="TRANSCRIBE";
                check(!controls.request("START",leaseA,"TALK") && requests===1,"mode change no effect");
                controls.controlSnapshot={lease:leaseA,mode:"TRANSCRIBE",verified:true,status:"READY",allowed:["LISTEN","INSERT"]};
                check(controls.request("LISTEN",leaseA,"TRANSCRIBE"),"listen");
                check(controls.request("INSERT",leaseA,"TRANSCRIBE"),"reviewed insert");
                check(!controls.request("SEND",leaseA,"TRANSCRIBE"),"no direct model send");
                controls.viewLease=leaseB;
                check(!controls.request("LISTEN",leaseA,"TRANSCRIBE") && !controls.request("LISTEN",leaseB,"TRANSCRIBE"),"revoked lease");
                controls.mode="READ";
                controls.controlSnapshot={lease:leaseB,mode:"READ",verified:true,status:"READY",allowed:["READ","STOP"]};
                check(controls.request("READ",leaseB,"READ") && controls.request("STOP",leaseB,"READ"),"read stop");
                controls.controlSnapshot={lease:leaseB,mode:"READ",verified:false,allowed:["READ"]};
                check(!controls.request("READ",leaseB,"READ") && requests===5,"unverified held");
                console.log("CHERRY_AUDIO_MODE_PASS"); Qt.quit();
            } catch(e) { console.error("CHERRY_AUDIO_MODE_FAIL "+e.message); Qt.exit(1); }
        }
    }
}
