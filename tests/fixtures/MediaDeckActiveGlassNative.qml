// Private native Wayland fixture: real PX-0 and PX-3 display, no playback or host data.
import QtQuick
import Quickshell
import qs.components as Components
import "widgets"

ShellRoot {
    id: probe
    property int step: -2
    property bool capturing: false
    property string originalGeometry: ""
    MediaDeckW { id: deck; menuOpen: false }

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
    function save(frame, trayFrame, name) {
        capturing = true;
        const out = Quickshell.env("HIFI_ACTIVE_GLASS_OUT") + "/" + name;
        if (!frame.grabToImage(img => {
            if (!probe.require(img.saveToFile(out + "-px0.png"), "save PX0 " + name)) return;
            if (!trayFrame.grabToImage(trayImage => {
                if (!probe.require(trayImage.saveToFile(out + "-px3.png"), "save PX3 " + name)) return;
                probe.step++;
                probe.capturing = false;
            })) probe.require(false, "render PX3 " + name);
        })) require(false, "render PX0 " + name);
    }
    Component.onCompleted: {
        if (!probe.require(deck.activeScreenGlassPreview, "actual default applies the active glass")) return;
        deck.activeScreenGlassPreview = false;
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
            const tray = probe.find(deck.contentItem, "mediaDeckContextTray");
            const trayFrame = probe.find(tray, "mediaDeckContextTrayChassis");
            const px3 = probe.find(trayFrame, "mediaDeckContextTrayScreen");
            const display = probe.find(deck.contentItem, "mediaDeckMainScreenPocket");
            const cassette = probe.find(deck.contentItem, "mediaDeckCassetteScreenPocket");
            const track = probe.find(display, "mediaDeckDisplayTrack");
            const dark = probe.find(display, "mediaDeckGlassWash");
            const active = probe.find(display, "mediaDeckActiveScreenGlass");
            const cassetteDark = probe.find(cassette, "mediaDeckGlassWash");
            const trayDark = probe.find(px3, "mediaDeckGlassWash");
            const trayActive = probe.find(px3, "mediaDeckActiveScreenGlass");
            const trayLabel = probe.find(px3, "mediaDeckContextTrayIdleLabel");
            if (probe.step === 5) {
                if (!probe.require(!deck.menuOpen && !active && !dark && !trayActive && !trayDark,
                      "closed deck retires both screen materials")) return;
                console.info("HIFI_ACTIVE_GLASS_PASS"); Qt.quit(); return;
            }
            if (!frame || !display || !cassette || !deck.visible || !track || !tray || !trayFrame || !px3 || !trayLabel) return;
            if (probe.step === -2) {
                if (!deck.contextTrayMenuOpen) deck.toggleContextTray();
                probe.step++; return;
            }
            if (probe.step === -1) {
                if (!deck.contextTrayMenuOpen || !deck.contextTrayOutside || !tray.enabled) return;
                probe.step++; return;
            }
            if (!probe.require(track.text.includes("GLASS MATERIAL STUDY")
                  && Qt.colorEqual(track.color, Components.Colors.white)
                  && track.font.pixelSize === 12 && track.elide === Text.ElideRight
                  && cassetteDark && cassetteDark.clip
                  && !probe.find(cassette, "mediaDeckActiveScreenGlass")
                  && trayLabel.visible && trayLabel.font.pixelSize === 11,
                  "actual content and unmodified cassette screen")) return;
            const geometry = [probe.rect(display,frame),probe.rect(cassette,frame),probe.rect(track,frame),
                probe.rect(px3,trayFrame),probe.rect(trayLabel,trayFrame)].join(" ");
            if (probe.step === 0) {
                if (!probe.require(dark && dark.clip && !active && trayDark && trayDark.clip && !trayActive, "original subdued fallback")) return;
                probe.originalGeometry = geometry;
                console.info("HIFI_ACTIVE_GLASS_RECTS", probe.rect(dark,frame),
                    probe.rect(cassetteDark,frame),probe.rect(track,frame),
                    probe.rect(trayDark,trayFrame),probe.rect(trayLabel,trayFrame));
                probe.save(frame, trayFrame, "subdued");
            } else if (probe.step === 1) {
                deck.activeScreenGlassPreview = true; probe.step++;
            } else if (probe.step === 2) {
                const glow = probe.find(active,"mediaDeckActiveScreenGlassHash");
                const trayGlow = probe.find(trayActive,"mediaDeckActiveScreenGlassHash");
                if (!probe.require(active && active.clip && !dark && glow && glow.sourceAttached
                    && glow.radius === Components.VisualLanguage.textHashRadius
                    && glow.samples === Components.VisualLanguage.textHashSamples
                    && trayActive && trayActive.clip && !trayDark && trayGlow && trayGlow.sourceAttached
                    && trayGlow.radius === Components.VisualLanguage.textHashRadius
                    && trayGlow.samples === Components.VisualLanguage.textHashSamples
                    && geometry === probe.originalGeometry,
                    "shared hash active only on PX-0 and PX-3, layout unchanged")) return;
                probe.save(frame, trayFrame, "active");
            } else if (probe.step === 3) {
                deck.activeScreenGlassPreview = false; probe.step++;
            } else if (probe.step === 4) {
                if (!probe.require(dark && !active && trayDark && !trayActive && geometry === probe.originalGeometry,
                    "subdued fallback restored")) return;
                probe.save(frame, trayFrame, "restored");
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
