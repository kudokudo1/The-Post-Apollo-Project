import QtQuick
import QtQuick.Window
import "../../services/system" as Shared
import "../../services/system/SystemDetailDemand.js" as Demand

Window {
    id: h
    visible: false
    property bool cpuVisible: false
    property bool appVisible: false
    property bool favorites: false
    property bool legacy: false
    property int cpuPublications: 0
    property int appPublications: 0
    property int effectiveInterval: Demand.periodicInterval(cpuVisible,appVisible,favorites)
    property alias source: telemetry
    Shared.SystemTelemetry {
        id: telemetry
        periodicIntervalMs: h.legacy ? 0 : h.effectiveInterval
        contributorDemand: Demand.contributorKinds([
            {entry: h.cpuVisible ? {category:"MEMORY"} : null,subscribed:true},
            {entry: h.appVisible ? {category:"CPU"} : null,subscribed:true}
        ])
        onRefreshed: {
            // Both real consumers receive the same accepted observation.
            if(h.cpuVisible)h.cpuPublications++
            if(h.appVisible)h.appPublications++
        }
    }
    // Exact pre-migration consumer clocks, reproduced only to measure A/B
    // with the same actual service and same bounded synthetic custody delay.
    Timer{interval:1900;repeat:true;running:h.legacy&&h.cpuVisible;onTriggered:telemetry.refresh()}
    Timer{interval:h.appVisible?1900:10000;repeat:true;running:h.legacy&&(h.appVisible||h.favorites);onTriggered:telemetry.refresh()}
    function accounting(){return telemetry.readAcquisitionAccounting();}
    function refreshExplicitly(){telemetry.refresh();}
}
