// Stage at checkout root. Use a private audio/network-free Wayland session.
import QtQuick
import Quickshell
import qs.components
import "widgets"

ShellRoot {
    id: witness
    MediaDeckW {
        id: deck
        menuOpen: true
        panelWidth: 520
        selectedOutput: Quickshell.screens[0]
    }
    property int step: 0
    property int attempts: 0

    function find(item, name) {
        if (!item) return null;
        if (item.objectName === name) return item;
        for (const child of item.children || []) {
            const hit = find(child, name);
            if (hit) return hit;
        }
        return null;
    }
    function check(ok, label) {
        if (!ok) {
            console.error("HIFI_LAMP_GLOW_FAIL", step, label);
            Qt.callLater(() => Qt.exit(1));
        }
        return ok;
    }
    Timer {
        interval: 240
        running: true
        repeat: true
        onTriggered: {
            if (++witness.attempts > 44) { witness.check(false, "deadline"); return; }
            const frame = witness.find(deck.contentItem,"mediaDeckHousingFrame");
            if (!frame || frame.width !== deck.panelWidth) return;
            const lamps = ["Source","Results","Now"].map(name =>
                witness.find(frame,"mediaDeckBrowserLamp_"+name));
            if (lamps.some(lamp => !lamp)) return;
            const off = witness.step % 4 === 3;
            const zone = off ? 1 : witness.step % 4;
            const glows = lamps.map(lamp => witness.find(lamp,"mediaDeckBrowserLampGlow"));
            if (!witness.check(lamps.every((lamp,index) => {
                const glow = glows[index];
                const active = !off && index === zone;
                return lamp.width === 7 && lamp.height === 15 && lamp.lit === active
                    && (active ? glow && glow.visible
                                && glow.safeSource === witness.find(lamp,"mediaDeckBrowserLampInk")
                                && glow.radius === VisualLanguage.actionContentGlowRadius
                                && glow.samples === VisualLanguage.actionContentGlowSamples
                                && glow.opacity === VisualLanguage.actionContentSelectedOpacity
                                && Qt.colorEqual(glow.color, Colors.yellow)
                              : !glow);
            }),"one standard sampled inner-art glow only; unlit or Empress stays dark")) return;
            console.warn("HIFI_LAMP_GLOW_RESULT",frame.width,deck.transportMode,zone);
            ++witness.step;
            if (witness.step === 8) {
                console.warn("HIFI_LAMP_GLOW_NATIVE_PASS");
                Qt.callLater(() => Qt.quit());
                return;
            }
            if (witness.step === 4) deck.panelWidth = 360;
            deck.transportMode = witness.step % 4 === 3 ? "mpris" : "mpd";
            deck.navigationZone = witness.step % 4 === 3 ? 1 : witness.step % 4;
        }
    }
    Component.onCompleted: deck.navigationZone = 0
}
