import QtQuick
import QtQuick.Window
import Quickshell
import "widgets"
import "widgets/cpuplus"
import "services/forest/ForestCapacityPolicy.js" as CapacityPolicy

// No real Forest instance, provider/account/model inventory, or CHECK execution.
// The actual owner popup stays unopened/disabled; synthetic bounded readouts
// exercise both real consumer surfaces, not host measurements or admission.
ShellRoot {
    id: host
    property int phase: 0
    property int ticks: 0
    property double baselineSequence: 0
    property var projected: diagnostic.passiveCapacityReport
    TomographW { id: tomograph; screen: Quickshell.screens[0]; forestCapacityReport: host.projected }
    Window {
        width: 520; height: 640; visible: true
        ForestDiagnosticsMenu {
            id: diagnostic
            visible: false
            checkEnabled: false
        }
        CpuPlusResourceDiagnosticsPane {
            id: cpu
            anchors.fill: parent
            subject: "SYSTEM"
            forestCapacityReport: host.projected
        }
    }
    function find(item,predicate) {
        if (!item) return null
        if (predicate(item)) return item
        for(const child of (item.children || [])) {
            const result=find(child,predicate)
            if(result) return result
        }
        return null
    }
    function require(ok,label) {
        if(!ok) { console.error("FOREST_CAPACITY_NATIVE_FAIL "+label); Qt.exit(1);return false }
        console.info("FOREST_CAPACITY_NATIVE_STEP "+label);return true
    }
    function contains(scope,text) {
        return !!find(scope,i=>i.visible && typeof i.text==="string" && i.text.includes(text))
    }
    Timer {
        interval: 500;running:true;repeat:true
        onTriggered: {
            if(++host.ticks>30){host.require(false,"timeout");return}
            if(!tomograph.screen)return
            const readout=host.find(cpu,i=>i.objectName==="cpuplusForestCapacityObservation")
            if(!readout)return
            switch(host.phase){
            case 0:
                if(!host.require(diagnostic.passiveCapacityReport.status==="NOT_CHECKED","existing disabled Forest diagnostic reports NOT_CHECKED without acquisition"))return
                if(!host.require(readout.visible && readout.text.includes("NOT_CHECKED"),"CPU++ SYSTEM initial report"))return
                if(!host.require(tomograph.toggle(),"Tomograph actual dock toggle"))return
                host.phase=1;return
            case 1: {
                const button=host.find(tomograph.contentItem,i=>i.label==="Forest Capacity Diagnostic" && i.visible && typeof i.leftClicked==="function")
                if(!button)return
                button.leftClicked(null)
                if(!host.require(tomograph.selectedServiceId==="forest-capacity-diagnostic","native subject selection"))return
                host.phase=2;return
            }
            case 2:
                if(!host.require(host.contains(tomograph.contentItem,"FOREST P2C") && host.contains(tomograph.contentItem,"NOT_CHECKED / EXPLICIT CHECK"),"native reported-state initial"))return
                const activity = host.find(tomograph.contentItem,i=>i.label==="ACTIVITY / NOT CONNECTED" && i.available===false)
                const resources = host.find(tomograph.contentItem,i=>i.label==="RESOURCES / NOT CONNECTED" && i.available===false)
                if(!host.require(!!activity && !!resources,"overview only; disabled actual instrument buttons"))return
                host.baselineSequence=tomograph.historySequence
                host.projected=CapacityPolicy.passiveReport("OBSERVED",{hostRam:"12288",cpuVisible:"16",cpuAffinity:"8",model:{name:"PRIVATE"},gpuCards:[{card:"PRIVATE"}]})
                host.phase=3;return
            case 3:
                if(!host.require(readout.text.includes("12288 MiB") && readout.text.includes("VISIBLE 16 / AFFINITY 8") && !readout.text.includes("PRIVATE"),"CPU++ existing sanitized owner hints"))return
                if(!host.require(host.contains(tomograph.contentItem,"12288 MiB") && host.contains(tomograph.contentItem,"NOT RESOURCE ADMISSION"),"Tomograph same bounded hints and scope"))return
                host.projected=CapacityPolicy.passiveReport("STALE",{hostRam:"12288",cpuVisible:"16",cpuAffinity:"8"})
                host.phase=4;return
            case 4:
                if(!host.require(readout.text.includes("STALE") && !readout.text.includes("12288"),"CPU++ expired hints clear"))return
                if(!host.require(host.contains(tomograph.contentItem,"FOREST P2C") && host.contains(tomograph.contentItem,"STALE / EXPLICIT CHECK") && !host.contains(tomograph.contentItem,"12288 MiB"),"Tomograph expired hints clear"))return
                if(!host.require(tomograph.historySequence===host.baselineSequence,"no history written by capacity projection"))return
                // Some other default owner statuses are undefined in fixture;
                // the P2C projection itself never invokes recordActivity.
                console.info("FOREST_CAPACITY_NATIVE_PASS")
                Qt.quit();return
            }
        }
    }
}
