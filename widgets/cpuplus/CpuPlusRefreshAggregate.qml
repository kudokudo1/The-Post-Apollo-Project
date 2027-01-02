import QtQuick
import "../../components"

// Presentation-only aggregate. Every expected terminal result belongs to the
// exact existing collector and the exact mounted memory pane at admission.
// No polling, invented progress or extra acquisition is owned here.
Item {
    id: aggregate
    visible: false
    property var telemetryOwner: null
    property var memoryOwner: null
    property bool scopeOpen: false
    property string scopeIdentity: ""
    readonly property alias lifecycle: lifecycle
    readonly property bool available: scopeOpen && !lifecycle.busy
        && telemetryOwner?.canExplicitReadback===true
        && typeof telemetryOwner.requestExplicitReadback==="function"
        && (!memoryOwner || (memoryOwner.canExplicitReadback===true
            && typeof memoryOwner.requestExplicitReadback==="function"))
    property bool telemetryPending: false
    property bool memoryPending: false
    property bool anyFailure: false
    RepeatOperationLifecycle { id: lifecycle }
    onScopeOpenChanged: cancelScope()
    onScopeIdentityChanged: cancelScope()
    onTelemetryOwnerChanged: cancelScope()
    onMemoryOwnerChanged: cancelScope()
    function cancelScope() {
        if(lifecycle.busy)lifecycle.invalidate(lifecycle.ticket)
        else lifecycle.reset()
        telemetryPending=false;memoryPending=false;anyFailure=false;
    }
    function settleIfReady(ticket) {
        if(!telemetryPending&&!memoryPending)
            lifecycle.complete(ticket,anyFailure?"failure":"success")
    }
    function request() {
        if(!available)return false;
        const telemetry=telemetryOwner, memory=memoryOwner;
        const ticket=lifecycle.begin(scopeIdentity);
        if(!ticket)return false;
        telemetryPending=true;memoryPending=!!memory;anyFailure=false;
        if(!telemetry.requestExplicitReadback(ticket)){
            telemetryPending=false;memoryPending=false;anyFailure=true;settleIfReady(ticket);return false;
        }
        if(memory && lifecycle.ticket===ticket && memory===memoryOwner && !memory.requestExplicitReadback(ticket)){
            memoryPending=false;anyFailure=true;settleIfReady(ticket);
        }
        return true;
    }
    function accept(ticket,ok,memory) {
        if(!lifecycle.busy || ticket!==lifecycle.ticket)return;
        if(memory){
            if(!memoryPending)return;
            memoryPending=false;
        }else{
            if(!telemetryPending)return;
            telemetryPending=false;
        }
        if(ok!==true)anyFailure=true;
        settleIfReady(ticket);
    }
    Connections {
        target: aggregate.telemetryOwner
        ignoreUnknownSignals: true
        function onExplicitReadbackSettled(ticket,ok){aggregate.accept(ticket,ok,false)}
    }
    Connections {
        target: aggregate.memoryOwner
        ignoreUnknownSignals: true
        function onExplicitReadbackSettled(ticket,ok){aggregate.accept(ticket,ok,true)}
    }
}
