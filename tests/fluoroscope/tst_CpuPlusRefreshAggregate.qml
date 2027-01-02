import QtQuick
import QtTest
import "../../components" as C
import "../../widgets/cpuplus" as CPU
Item {
    id:root;width:372;height:200
    QtObject {
        id:telemetry
        property bool canExplicitReadback:true
        property var pending:null
        property int calls:0
        signal explicitReadbackSettled(var ticket,bool ok)
        function requestExplicitReadback(ticket){if(!canExplicitReadback||pending)return false;pending=ticket;calls++;return true}
        function complete(ok){const old=pending;pending=null;explicitReadbackSettled(old,ok)}
    }
    QtObject {
        id:memory
        property bool canExplicitReadback:true
        property var pending:null
        property int calls:0
        signal explicitReadbackSettled(var ticket,bool ok)
        function requestExplicitReadback(ticket){if(!canExplicitReadback||pending)return false;pending=ticket;calls++;return true}
        function complete(ok){const old=pending;pending=null;explicitReadbackSettled(old,ok)}
    }
    CPU.CpuPlusRefreshAggregate {
        id:aggregate
        telemetryOwner:telemetry;memoryOwner:memory;scopeOpen:true;scopeIdentity:"MEMORY"
    }
    C.Fluoroscope {
        id:scope;anchors.fill:parent
        refreshEnabled:aggregate.available
        refreshLifecycle:aggregate.lifecycle
        onRefreshRequested:aggregate.request()
    }
    TestCase {
        name:"CpuPlusReadbackAggregate";when:windowShown
        function click(){const cuff=findChild(scope,"fluoroscopeRefreshCuff");verify(cuff);mouseClick(cuff,cuff.width/2,cuff.height/2,Qt.LeftButton)}
        function test_exact_two_children_and_switch() {
            compare(aggregate.lifecycle.phase,"idle")
            verify(!findChild(scope,"fluoroscopeRefreshLifecycleArtwork"))
            telemetry.canExplicitReadback=false;click();compare(telemetry.calls,0);compare(memory.calls,0)
            telemetry.canExplicitReadback=true;click()
            compare(aggregate.lifecycle.phase,"running");compare(telemetry.calls,1);compare(memory.calls,1)
            verify(!scope.refreshEnabled)
            const old=telemetry.pending
            verify(findChild(scope,"fluoroscopeRefreshLifecycleArtwork"))
            click();compare(telemetry.calls,1);compare(memory.calls,1)
            telemetry.explicitReadbackSettled({generation:99},true)
            compare(aggregate.lifecycle.phase,"running")
            memory.complete(true);compare(aggregate.lifecycle.phase,"running")
            telemetry.complete(true);compare(aggregate.lifecycle.phase,"success")
            click();compare(telemetry.calls,2);compare(memory.calls,2)
            telemetry.explicitReadbackSettled(old,true);compare(aggregate.lifecycle.phase,"running")
            telemetry.complete(false);compare(aggregate.lifecycle.phase,"running")
            memory.complete(true);compare(aggregate.lifecycle.phase,"failure")
            click();const previous=telemetry.pending
            aggregate.scopeIdentity="CPU";compare(aggregate.lifecycle.phase,"cancelled");aggregate.memoryOwner=null
            compare(aggregate.lifecycle.phase,"idle")
            memory.complete(true);telemetry.complete(true)
            verify(aggregate.lifecycle.phase==="cancelled"||aggregate.lifecycle.phase==="idle")
            click();compare(aggregate.lifecycle.phase,"running");compare(memory.calls,3)
            telemetry.explicitReadbackSettled(previous,true);compare(aggregate.lifecycle.phase,"running")
            telemetry.complete(true);compare(aggregate.lifecycle.phase,"success")
            aggregate.scopeOpen=false;compare(aggregate.lifecycle.phase,"idle");wait(20);verify(!findChild(scope,"fluoroscopeRefreshLifecycleArtwork"))
        }
    }
}
