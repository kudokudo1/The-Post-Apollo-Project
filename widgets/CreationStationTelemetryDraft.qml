import QtQuick
import "CreationStationTelemetryPolicy.js" as Policy

QtObject {
    id:d
    objectName:"creationStationTelemetryDraft"
    property var style:Policy.initial()
    property QtObject editHistory:CreationStationEditHistory {
        capture:()=>d.style
        restore:value=>{d.style=value;d.revision++;return true;}
    }
    readonly property bool canUndoEdit:editHistory.canUndo
    readonly property bool canRedoEdit:editHistory.canRedo
    function undoEdit(){return editHistory.traverse(false);}
    function redoEdit(){return editHistory.traverse(true);}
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
    function set(key,value){const next=Policy.edit(style,key,value);if(!next)return false;const before=editHistory.snap(),resize=next.slots!==style.slots;style=next;if(resize)revision++;editHistory.record(before);return true;}
    function advance(){phase=(phase+13)%10000;revision++;}
    function reset(){const before=editHistory.snap();style=Policy.initial();phase=0;revision++;editHistory.record(before);}
}
