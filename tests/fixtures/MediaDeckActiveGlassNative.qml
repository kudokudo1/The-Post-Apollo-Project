// Private native Wayland fixture: real PX-0 display, no playback or host data.
import QtQuick
import Quickshell
import qs.components as Components
import "widgets"

ShellRoot {
    id: probe
    property int step: 0
    property bool capturing: false
    property string originalGeometry: ""
    MediaDeckW { id: deck; menuOpen: false; activeScreenGlassPreview: false }

    function require(ok, label) {
        if (!ok) { console.error("HIFI_ACTIVE_GLASS_FAIL " + label); Qt.exit(1); }
        return ok;
    }
    function find(item, name) {
        if (!item) return null;
        if (item.objectName === name) return item;
        for (const child of item.children || []) {
            const target = find(child, name);
            if (target) return target;
        }
        return null;
    }
    function rect(item, frame) {
        const pos = item.mapToItem(frame, 0, 0);
        return [Math.round(pos.x),Math.round(pos.y),Math.round(item.width),Math.round(item.height)].join(" ");
    }
    function save(frame, name) {
        capturing = true;
        if (!frame.grabToImage(img => {
            if (!probe.require(img.saveToFile(Quickshell.env("HIFI_ACTIVE_GLASS_OUT") + "/" + name + ".png"), "save " + name)) return;
            probe.step++;
            probe.capturing = false;
        })) require(false, "render " + name);
    }
    Component.onCompleted: {
        deck.hubMediaController.polling = false;
        deck.hubMediaController.snapshot = {
            session:{state:"pause",ownedByController:false},
            loaded:{ref:{source:"radio-browser"},item:{title:"GLASS MATERIAL STUDY"}},
            browse:{source:"local-mpd",items:Array.from({length:16}, (_,i) => ({
                title:"FIXTURE TRACK " + i, artist:"TEST PERFORMER",
                ref:{source:"local-mpd",kind:"track",id:"fixture-" + i}
            }))}
        };
        deck.menuOpen = true;
    }
    Timer {
        interval: 240
        repeat: true
        running: true
        onTriggered: {
            if (probe.capturing) return;
            const frame = probe.find(deck.contentItem, "mediaDeckHousingFrame");
            const display = probe.find(deck.contentItem, "mediaDeckMainScreenPocket");
            const cassette = probe.find(deck.contentItem, "mediaDeckCassetteScreenPocket");
            const track = probe.find(display, "mediaDeckDisplayTrack");
            const dark = probe.find(display, "mediaDeckGlassWash");
            const active = probe.find(display, "mediaDeckActiveScreenGlass");
            const cassetteDark = probe.find(cassette, "mediaDeckGlassWash");
            if (probe.step === 5) {
                if (!probe.require(!deck.menuOpen && !active && !dark,
                      "closed deck retires both screen materials")) return;
                console.info("HIFI_ACTIVE_GLASS_PASS"); Qt.quit(); return;
            }
            if (!frame || !display || !cassette || !deck.visible || !track) return;
            if (!probe.require(track.text.includes("GLASS MATERIAL STUDY")
                  && Qt.colorEqual(track.color, Components.Colors.white)
                  && track.font.pixelSize === 12 && track.elide === Text.ElideRight
                  && cassetteDark && cassetteDark.clip
                  && !probe.find(cassette, "mediaDeckActiveScreenGlass"),
                  "actual content and unmodified cassette screen")) return;
            const geometry = [probe.rect(display,frame),probe.rect(cassette,frame),probe.rect(track,frame)].join(" ");
            if (probe.step === 0) {
                if (!probe.require(dark && dark.clip && !active, "original subdued fallback")) return;
                probe.originalGeometry = geometry;
                console.info("HIFI_ACTIVE_GLASS_RECTS", probe.rect(dark,frame),
                    probe.rect(cassetteDark,frame),probe.rect(track,frame));
                probe.save(frame, "subdued");
            } else if (probe.step === 1) {
                deck.activeScreenGlassPreview = true; probe.step++;
            } else if (probe.step === 2) {
                const glow = probe.find(active,"mediaDeckActiveScreenGlassHash");
                if (!probe.require(active && active.clip && !dark && glow && glow.sourceAttached
                    && glow.radius === Components.VisualLanguage.textHashRadius
                    && glow.samples === Components.VisualLanguage.textHashSamples
                    && geometry === probe.originalGeometry,
                    "shared hash active only on PX-0, layout unchanged")) return;
                probe.save(frame, "active");
            } else if (probe.step === 3) {
                deck.activeScreenGlassPreview = false; probe.step++;
            } else if (probe.step === 4) {
                if (!probe.require(dark && !active && geometry === probe.originalGeometry,
                    "subdued fallback restored")) return;
                probe.save(frame, "restored");
            }
        }
    }
    // Save callback advances to state 5. Retire the open deck before the
    // timer's closed-state check; the opt-in flag deliberately remains set.
    onStepChanged: if (step === 5) {
        deck.activeScreenGlassPreview = true;
        deck.menuOpen = false;
    }
    Timer { interval: 15000; running: true; onTriggered: probe.require(false, "deadline") }
}
