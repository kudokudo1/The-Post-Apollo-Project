import QtQuick
import Quickshell
import Quickshell.Io

// One exact PX-9 MPD software output, not a sink, system master or PX6 fader.
Scope {
    id: control
    required property bool observing
    required property string peer
    readonly property bool eligible: observing && /^[0-9]+:[0-9]+$/.test(peer)
    property string epoch: ""
    property int level: -1
    property int generation: 0
    property var deferred: null
    readonly property string ticket: eligible && epoch.length===32 && level>=0 ? JSON.stringify([peer,generation,epoch]) : ""
    readonly property bool busy: command.running
    function invalidate() {
        generation++;epoch="";level=-1;deferred=null;
        if(command.running)command.running=false;
        else if(eligible)Qt.callLater(refresh);
    }
    onEligibleChanged:invalidate()
    onPeerChanged:invalidate()
    Component.onCompleted:refresh()
    function run(action,percent) {
        if(!eligible||command.running)return false;
        command.ownerPeer=peer;command.ownerGeneration=generation;
        command.expectedEpoch=action==="hifi-gain-set"?epoch:"";
        const args=["/usr/bin/python3","-B",Quickshell.shellPath("scripts/media/media_controller_cli.py"),
            "--owned-optical","--owned-optical-peer",peer,action];
        if(command.expectedEpoch)args.push(epoch,String(percent));
        command.exec(args);return true;
    }
    function refresh(){return run("hifi-gain-read",0);}
    function setLevel(expected,percent){
        if(!expected||expected!==ticket||!Number.isInteger(percent)||percent<0||percent>100)return false;
        if(command.running){deferred={ticket:expected,percent};return true;}
        return percent===level || run("hifi-gain-set",percent);
    }
    Timer {interval:1800;repeat:true;running:control.eligible;onTriggered:control.refresh()}
    Process {
        id:command
        property string ownerPeer:""
        property int ownerGeneration:-1
        property string expectedEpoch:""
        stdout:StdioCollector {id:reply}
        onExited: code=>{
            if(!control.eligible||ownerPeer!==control.peer||ownerGeneration!==control.generation){
                if(control.eligible)Qt.callLater(control.refresh);return;
            }
            let result=null;
            try{const packet=JSON.parse(reply.text);if(code===0&&packet.ok===true)result=packet.result;}catch(_){}
            if(!/^[a-f0-9]{32}$/.test(result?.epoch??"")||!Number.isInteger(result?.percent)
                    ||result.percent<0||result.percent>100||(expectedEpoch&&result.epoch!==expectedEpoch)){
                control.epoch="";control.level=-1;control.deferred=null;return;
            }
            control.epoch=result.epoch;control.level=result.percent;
            const next=control.deferred;control.deferred=null;
            if(next)Qt.callLater(()=>control.setLevel(next.ticket,next.percent));
        }
    }
}
