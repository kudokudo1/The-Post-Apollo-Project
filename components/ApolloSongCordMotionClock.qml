pragma Singleton

import QtQuick

// One paint clock for the entire ApolloSong family, not one timer per cable.
// A batch has one timestamp and at most one callback per owner. Owners
// requeue only while a visible wave remains; an idle clock has no ticks.
QtObject {
    id: clock
    property var pending: []
    property Timer ticker: Timer {
        interval: 16
        repeat: true
        onTriggered: clock.step(Date.now())
    }
    function request(owner) {
        if (!owner || pending.indexOf(owner)>=0) return;
        pending=pending.concat([owner]);
        if (!ticker.running) ticker.start();
    }
    function forget(owner) {
        pending=pending.filter(candidate=>candidate && candidate!==owner);
        if (!pending.length) ticker.stop();
    }
    function step(now) {
        const batch=pending;
        pending=[];
        for (const owner of batch)
            if (owner && typeof owner.advanceBodyWave === "function" && owner.advanceBodyWave(now)) request(owner);
        if (!pending.length) ticker.stop();
    }
}
