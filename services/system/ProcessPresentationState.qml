import QtQuick

QtObject {
    id: processPresentationState

    // Reusable live-process presentation state shared by task-manager views.
    // Telemetry acquisition remains in ProcessTelemetry; this object owns only
    // the rolling histories and presentation revisions derived from samples.

    property int taskHistoryPid: 0
    property bool taskRestoringSelection: false

    property var taskCpuHistory: []
    property var taskMemHistory: []
    // Selected-process observations only, never fabricated prehistory.
    property var taskExtraDetailHistories: ({rss: [], threads: [], io: [], age: [], swap: []})

    readonly property int taskHistoryLimit: 132
    readonly property int taskGraphScrollDuration: 920
    readonly property int taskMiniGraphScrollDuration: 1080
    readonly property int taskCombiRenderPointLimit: taskHistoryLimit

    // Hidden AppControl graphs retain samples without thousands of per-snapshot
    // JS-array copies or map-property notifications. The visible view keeps
    // immutable snapshots for active graph bindings. Default is conservative
    // for standalone ProcessPresentationState consumers.
    property bool taskMiniHistoryKeepImmutable: true

    property var taskMiniCpuHistories: ({})
    property var taskMiniHunterMetricHistories: ({})

    property var taskHunterDetailHistories: ({
        cpu: [],
        mem: [],
        io: [],
        age: [],
        combined: []
    })
    property int taskHunterDetailHistoryRevision: 0

    // Favorites survive PID turnover, so their mini CPU histories also keep a
    // persistent-identity keyed form alongside the exact-PID histories.
    property var taskMiniCpuIdentityHistories: ({})

    // Explicit revisions are part of the presentation contract. QML does not
    // reliably invalidate every nested JS-array binding when an object-held
    // history is replaced.
    property int taskMiniHistoryRevision: 0
    property int taskMiniDisplayRevision: 0

    readonly property int taskMiniHistoryLimit: 48
    property int taskMiniPreloadSnapshots: 0
    readonly property int taskMiniPreloadTarget: taskMiniHistoryLimit

    // Explicit structural read of this state's selected histories only.
    // Array lengths are observable; engine backing capacity/heap bytes are not.
    function detailHistoryResourceUsage() {
        let arrays = 0;
        let samples = 0;
        let overLimit = 0;
        function count(series) {
            if (!Array.isArray(series)) return false;
            arrays++;
            samples += series.length;
            if (series.length > taskHistoryLimit) overLimit++;
            return true;
        }
        if (!count(taskCpuHistory) || !count(taskMemHistory)) return null;
        for (const key of ["cpu", "mem", "io", "age", "combined"])
            if (!taskHunterDetailHistories || !count(taskHunterDetailHistories[key])) return null;
        for (const key of ["rss", "threads", "io", "age", "swap"])
            if (!taskExtraDetailHistories || !count(taskExtraDetailHistories[key])) return null;
        return {arrays:arrays, samples:samples, limitPerSeries:taskHistoryLimit,
                overLimitSeries:overLimit, selectionRetained:taskHistoryPid>0,
                allocatedSlots:null, heapBytes:null};
    }

    function resetDetailHistories() {
        taskHistoryPid = 0;
        taskCpuHistory = [];
        taskMemHistory = [];
        taskExtraDetailHistories = ({rss: [], threads: [], io: [], age: [], swap: []});
        taskHunterDetailHistories = ({
            cpu: [],
            mem: [],
            io: [],
            age: [],
            combined: []
        });
        taskHunterDetailHistoryRevision += 1;
    }
}
