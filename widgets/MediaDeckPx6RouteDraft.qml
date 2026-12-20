import QtQuick

// Session settings only: no output discovery or mixer/audio instructions.
// A future verified route owner must explicitly validate a physical output,
// consume these values, and separately handle intentional activation.
QtObject {
    id: draft
    readonly property var ids: ["recorder", "library", "radio", "weather", "empress", "system"]
    readonly property var labels: ["REC", "LIB", "RAD", "WX", "EMP", "SYS"]
    property string cueKind: "main"
    property var cueTracks: []
    property int cueLevel: 0
    property string auxTap: "post"
    property int auxLevel: 0
    property var auxSends: ({})
    property bool cuePickerOpen: false
    property var cueMonitor: null
    readonly property string outputStatus: "NOT WIRED"
    signal cueSettingsEdited(string outputSerial, string kind, var trackIds, real level)
    signal auxSettingsEdited(string outputSerial, string tap, real level, var sends)

    function publishCueDraft() {
        cueSettingsEdited("", cueKind, cueKind === "tracks" ? cueTracks.slice() : [], cueLevel / 100);
    }
    function publishAuxDraft() {
        const values = {};
        for (const id of ids) values[id] = sendPercent(id) / 100;
        auxSettingsEdited("", auxTap, auxLevel / 100, values);
    }
    function sendPercent(id) { return auxSends[id] ?? 0; }
    function validPercent(percent) {
        return Number.isInteger(percent) && percent >= 0 && percent <= 100;
    }
    function setCueKind(kind) {
        if ((kind !== "main" && kind !== "tracks") || cueKind === kind) return;
        cueKind = kind;
        publishCueDraft();
    }
    function toggleCueTrack(id) {
        if (cueKind !== "tracks" || !ids.includes(id)) return;
        cueTracks = cueTracks.includes(id) ? cueTracks.filter(track => track !== id)
            : ids.filter(track => track === id || cueTracks.includes(track));
        publishCueDraft();
    }
    function setRouteLevel(which, percent) {
        if (!validPercent(percent)) return;
        if (which === "cue" && cueLevel !== percent) {
            cueLevel = percent;
            publishCueDraft();
        } else if (which === "aux" && auxLevel !== percent) {
            auxLevel = percent;
            publishAuxDraft();
        }
    }
    function setAuxTap(tap) {
        if ((tap !== "pre" && tap !== "post") || auxTap === tap) return;
        auxTap = tap;
        publishAuxDraft();
    }
    function setAuxSend(id, percent) {
        if (!ids.includes(id) || !validPercent(percent) || sendPercent(id) === percent) return;
        auxSends = Object.assign({}, auxSends, {[id]: percent});
        publishAuxDraft();
    }
}
