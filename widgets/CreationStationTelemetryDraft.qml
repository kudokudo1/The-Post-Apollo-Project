import QtQuick
import "CreationStationTelemetryPolicy.js" as Policy

QtObject {
    id:d
    objectName:"creationStationTelemetryDraft"
    property var style:Policy.initial()
    property string metric:"cpu"
    property string selectedInk:"trace"
    property int phase:0
    property int revision:0
    readonly property var metricIds:Policy.metrics
    readonly property var limits:Policy.limits
    readonly property var samples:Policy.trace(metric,style.slots,phase)
    readonly property real minimum:Math.min(...samples)
    readonly property real maximum:Math.max(...samples)
    function selectMetric(id){if(!metricIds.includes(id))return false;metric=id;revision++;return true;}
    function selectInk(id){if(!["trace","grid","fill"].includes(id))return false;selectedInk=id;return true;}
    function set(key,value){const next=Policy.edit(style,key,value);if(!next)return false;const resize=next.slots!==style.slots;style=next;if(resize)revision++;return true;}
    function advance(){phase=(phase+13)%10000;revision++;}
    function reset(){style=Policy.initial();phase=0;revision++;}
}
