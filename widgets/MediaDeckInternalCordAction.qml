import QtQuick

// Middle click is a visual interaction. No transport, patch assignment or
// pin state changes when tracing; a belt only moves an already loose mate.
QtObject {
    id: action
    required property var owner
    required property var leads
    required property string freeEnd
    property var trip: null
    property real progress: 0
    property string tracedCord: ""
    property var tracedHeads: []

    property Timer traceTimer: Timer {
        interval: 760
        onTriggered: action.clearTrace()
    }
    property NumberAnimation animation: NumberAnimation {
        target: action
        property: "progress"
        from: 0
        to: 1
        duration: 130
        easing.type: Easing.OutCubic
        onFinished: action.finish()
    }

    function isLoose(name) {
        return !!name && (name === freeEnd || !!owner.floatingJacks[name])
            && owner.patchRegistry.fitted(name)?.visible !== true;
    }
    function pair(name) {
        if (!name || !owner.looseCordInputHot) return null;
        const lead = leads.find(lead => !!lead?.run && lead.stowHeads?.length === 2
            && lead.stowHeads.every(Boolean) && lead.stowHeads.includes(name));
        return lead ? {lead, mate: lead.stowHeads.find(end => end !== name)} : null;
    }
    function available(name) {
        const ends = pair(name);
        return !!ends && (isLoose(ends.mate) || !isLoose(name));
    }
    function position(name) {
        if (!trip || name !== trip.name) return null;
        return Qt.point(trip.from.x + (trip.to.x - trip.from.x) * progress,
            trip.from.y + (trip.to.y - trip.from.y) * progress);
    }
    function finish() {
        if (!trip) return;
        const name = trip.name, where = position(name);
        animation.stop();
        owner.setJackUnplugged(name, true, where);
        trip = null;
    }
    function clearTrace() {
        traceTimer.stop();
        tracedCord = "";
        tracedHeads = [];
    }
    function retractLooseTo(name, where) {
        if (!owner.looseCordInputHot || !owner.screen || !isLoose(name)) return false;
        const grip = owner.jackGestureFor(name);
        if (!grip || grip.speaker || grip.pulled) return false;
        finish();
        clearTrace();
        const from = owner.plugRestingPosition(name) ?? Qt.point(owner.margins.left + grip.housing.x,
            owner.dragScreenTop + grip.housing.y);
        const to = Qt.point(Math.max(8, Math.min(owner.screen.width - grip.housing.width - 8, where.x)),
            Math.max(8, Math.min(owner.screen.height - grip.housing.height - 8, where.y)));
        progress = 0;
        trip = {name, from, to};
        animation.restart();
        return true;
    }
    function trigger(name) {
        const ends = pair(name);
        if (!ends) return;
        const mate = ends.mate;
        if (!isLoose(mate)) {
            if (isLoose(name)) return;
            tracedHeads = ends.lead.stowHeads.slice();
            tracedCord = ends.lead.objectName;
            traceTimer.restart();
            return;
        }
        const fixed = owner.jackGestureFor(name), loose = owner.jackGestureFor(mate);
        if (!fixed || !loose || !owner.screen || loose.speaker) return;
        finish();
        clearTrace();
        function pos(key, grip) {
            return owner.plugRestingPosition(key) ?? Qt.point(owner.margins.left + grip.housing.x,
                owner.dragScreenTop + grip.housing.y);
        }
        const fixedPos = pos(name, fixed), from = pos(mate, loose);
        const fw = fixed.housing.width, fh = fixed.housing.height;
        const lw = loose.housing.width, lh = loose.housing.height;
        const right = fixedPos.x + fw + 10, left = fixedPos.x - lw - 10;
        const to = Qt.point(Math.max(8, Math.min(owner.screen.width - lw - 8,
                right + lw + 8 <= owner.screen.width ? right : left)),
            Math.max(8, Math.min(owner.screen.height - lh - 8, fixedPos.y + (fh - lh) / 2 + 3)));
        if (!owner.floatingJacks[mate]) owner.setJackUnplugged(mate, true, from);
        progress = 0;
        trip = {name: mate, from, to};
        animation.restart();
    }
}
