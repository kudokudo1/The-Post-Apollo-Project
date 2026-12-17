// Stage as fixture-gain.qml at repository root; run only in a private Wayland session.
import QtQuick
import Quickshell
import "widgets"
ShellRoot {
    id: harness
    property int step: 0
    MediaDeckW { id: deck; menuOpen: true }
    function named(item, name) {
        if (!item) return null;
        if (item.objectName === name) return item;
        for (const child of item.children || []) {
            const match = named(child, name);
            if (match) return match;
        }
        return null;
    }
    Timer {
        interval: 100
        repeat: true
        running: true
        onTriggered: {
            if (!deck.visible || Math.abs(deck.width - deck.panelWidth) > 0.1) return;
            const bar = named(deck.contentItem, "mediaDeckSeekBar");
            if (!bar) return;
            const vol = named(deck.contentItem, "mediaDeckOwnedGain");
            const rew = named(bar.parent, "mediaDeckTransportKey_rewind5");
            const fwd = named(bar.parent, "mediaDeckTransportKey_forward5");
            const play = named(bar.parent, "mediaDeckTransportKey_play");
            const pause = named(bar.parent, "mediaDeckTransportKey_pause");
            if (!rew || !fwd || !play || !pause || !vol) return;
            const seekScale = named(bar, "mediaDeckSeekScale");
            const gainScale = named(vol, "hifi-owned-volume-fader");
            const seekTrack = named(seekScale, "selectorHorizontalTrack");
            const gainTrack = named(gainScale, "selectorHorizontalTrack");
            if (!seekScale || !gainScale || !seekScale.nativeHorizontalStep || !gainScale.nativeHorizontalStep
                || !seekTrack || !gainTrack || seekTrack.width <= seekTrack.height || gainTrack.width <= gainTrack.height)
                throw Error("Hi-Fi seek and gain require native horizontal tracks");
            if (bar.x !== play.x || Math.abs(bar.x + bar.width - pause.x - pause.width) > .1 ||
                bar.y !== rew.y || bar.height !== rew.height ||
                rew.x + rew.width >= bar.x || bar.x + bar.width >= fwd.x ||
                vol.mapToItem(bar.parent, 0, 0).y <= bar.y + bar.height || bar.seekable)
                throw Error("Seek notch or owned gain placement failed at " + deck.panelWidth);
            if (step === 0) {
                deck.panelWidth = 360;
                step++;
                return;
            }
            console.info("HIFI_DECK_SEEK_NOTCH_520_360_PASS");
            Qt.quit();
        }
    }
}
