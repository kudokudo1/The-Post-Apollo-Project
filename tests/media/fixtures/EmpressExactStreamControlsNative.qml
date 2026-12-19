// Stage in a fresh isolated D-Bus, Wayland and PipeWire fixture; never run against host audio.
import QtQuick
import QtTest
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import "widgets"
import "components" as Shared

ShellRoot {
    id: h
    MediaDeckW { id: deck; selectedOutput: Quickshell.screens.length ? Quickshell.screens[0] : null; menuOpen: true; sizeTick: Quickshell.env("HUSH_COMPACT_NATIVE") === "1" ? 0 : 67 }
    TestCase { id: input; when: false }
    Process { id: switchTrack }
    property int phase: 0
    property int ticks: 0
    property real originalA: -1
    property real originalB: -1
    property real observedA: -1
    property bool originalMuteA: false
    property bool originalMuteB: false
    property string serial: ""
    readonly property var nodes: Pipewire.ready ? Pipewire.nodes.values.filter(node => node.type === PwNodeType.AudioOutStream) : []
    PwObjectTracker { objects: h.nodes }
    function find(item, key) {
        if (!item) return null;
        if (item.objectName === key) return item;
        for (const child of item.children || []) {
            const found = find(child,key);
            if (found) return found;
        }
        return null;
    }
    function click(key) { input.mouseClick(key,key.width/2,key.height/2); }
    function clickHush(key) {
        const nextInk = deck.empressStream.muted ? Shared.Colors.green : Shared.Colors.red;
        const currentInk = deck.empressStream.muted ? Shared.Colors.red : Shared.Colors.green;
        input.mousePress(key, key.width/2, key.height/2);
        if (!h.check(key.pressed
                && Qt.colorEqual(h.find(key,"mediaDeckHushMuteArtwork").ink, Shared.Colors.black)
                && Qt.colorEqual(key.contentGlowColor, nextInk)
                && Qt.colorEqual(key.roundMoldedOuterGlowColor, currentInk),
                "held hush art goes black and the glow previews the next state")) return false;
        input.mouseRelease(key, key.width/2, key.height/2);
        return true;
    }
    function check(v, label) {
        if (!v) { console.error("EMPRESS_UI_FAIL",phase,label); Qt.exit(1); return false; }
        return true;
    }
    Timer {
        interval: 110; repeat: true; running: true
        onTriggered: {
            if (++h.ticks > 150) { h.check(false,"deadline"); return; }
            const a=h.nodes.find(n=>n.properties["node.name"]==="post-apollo-exact-alpha");
            const b=h.nodes.find(n=>n.properties["node.name"]==="post-apollo-exact-beta");
            const gain=deck.empressStream;
            const lib=h.find(deck.contentItem,"mediaDeckReceiverProgramCable_lib");
            const rad=h.find(deck.contentItem,"mediaDeckReceiverProgramCable_rad");
            const cord=h.find(deck.contentItem,"mediaDeckReceiverProgramCable_emp");
            const choose=h.find(gain,"mpris-explicit-volume-choose");
            const mute=h.find(deck.contentItem,"mediaDeckEmpressAudio_mute");
            const fader=h.find(gain,"mpris-explicit-volume-slider");
            if (h.phase===0) {
                if (!(a && b && a.ready && b.ready && a.audio && b.audio && a.audio.volume > .1 && b.audio.volume > .1)) return;
                const button=h.find(deck.contentItem,"mediaDeckModeRow")?.children.find(n=>n.label==="USE MPRIS");
                const owned=h.find(deck.contentItem,"hifi-owned-refresh");
                if (!button || !owned || !cord || !lib || !rad || deck.receiverReveal < 0.995) return;
                const bank=h.find(deck.contentItem,"mediaDeckReceiverSocketBank");
                if (!h.check(bank && bank.sockets===7 && bank.dropIndex(bank.socketCenter(3))===3,
                        "exactly seven physical positions, top four accept drops")) return;
                for (const [i, lead] of [lib,rad,cord].entries()) {
                    if (!h.check(bank.dropIndex(bank.socketCenter(i+4))===-1
                            && Math.abs(lead.receiverMouth.y-bank.socketCenter(i+4).y)<0.01
                            && h.find(deck.contentItem,"mediaDeckReceiverSendPlug_"+lead.sourceId)?.visible,
                            "bottom positions hold visible sends, not replay drop targets")) return;
                }
                const mode = h.find(deck.contentItem, "mediaDeckModeRow");
                const search = h.find(deck.contentItem, "mediaDeckSearchRow");
                const star = h.find(deck.contentItem, "mediaDeckMiniStarKey");
                const plus = h.find(deck.contentItem, "mediaDeckAddQueueKey");
                const minus = h.find(deck.contentItem, "mediaDeckRemoveListKey");
                const tuner = h.find(deck.contentItem, "mediaDeckTuningJoystick");
                const keys = [star, plus, minus];
                if (!mode || !search || !tuner || !keys.every(key=>key?.visible)) return;
                const rootItem = deck.contentItem;
                const top = star.mapToItem(rootItem,0,0).y;
                const bottom = minus.mapToItem(rootItem,0,minus.height).y;
                const rowTop = mode.mapToItem(rootItem,0,0).y;
                const rowBottom = search.mapToItem(rootItem,0,search.height).y;
                if (!h.check(Math.abs(top + bottom - rowTop - rowBottom) <= 1
                        && bottom + 3 < tuner.mapToItem(rootItem,0,0).y
                        && plus.y - (star.y + star.height) === 4
                        && minus.y - (plus.y + plus.height) === 4,
                        "the full key stack is centered across the mode/search rows, above the tuner")) return;
                const libSeat=lib.receiverMouth;
                const radSeat=rad.receiverMouth;
                if (!h.check([lib,rad,cord].every(lead => lead.visible && lead.opacity === 1),
                        "all three patch runs are opaque, including inactive sources")) return;
                const deckOut = h.find(deck.contentItem, "mediaDeckUnderbodyFreeLead");
                const deckOutPath = deckOut?.run;
                const deckOutFreePlug = h.find(deck.contentItem, "mediaDeckUnderbodyFreePlug");
                if (!h.check(lib.selected && lib.socketId==="receiver:send-1" && lib.inputSlot===1
                        && lib.targetSocketId==="px6:lib-in"
                        && lib.targetPlugName==="mediaDeckPx6TopInputPlug_3",
                        "Library uses its dedicated Receiver send and PX-6 LIB input")) return;
                if (!h.check(deckOut && deckOutFreePlug
                        && (deck.hifiTailFits ? !!deckOutPath && deckOut.visible && deckOutFreePlug.visible
                            : !deckOutPath && !deckOutFreePlug.visible),
                        "Deck Out uses its separate hanging end, only when it fits")) return;
                deck.catalogSource="radio-browser";
                if (!h.check([lib,rad,cord].every(lead => lead.visible && lead.opacity === 1)
                        && rad.selected && !lib.selected && rad.socketId==="receiver:send-2"
                        && rad.inputSlot===2 && rad.receiverMouth===radSeat && lib.receiverMouth===libSeat
                        && deckOut.run===deckOutPath,
                        "Radio changes neither opacity nor patch endpoints")) return;
                deck.catalogSource="local-mpd";
                if (!h.check(lib.selected && lib.receiverMouth===libSeat && rad.receiverMouth===radSeat
                        && h.find(deck.contentItem,"mediaDeckReceiverSendPlug_rad")?.visible,
                        "return to the same LIB connection with RAD parked")) return;
                if (!h.check(owned.label==="HI-FI UNAVAILABLE" && owned.moldedKeyUnpowered && !owned.available,
                        "MPD readout is a solid unavailable button")) return;
                const ownedRail=h.find(deck.contentItem,"hifi-owned-volume-fader");
                if (!h.check(ownedRail && Math.abs(owned.mapToItem(ownedRail,0,owned.height/2).y-ownedRail.height/2)<0.6,
                        "MPD button is vertically centered on the volume rail")) return;
                h.click(button);
                if (deck.transportMode!=="mpris") return;
                h.originalA=a.audio.volume; h.originalB=b.audio.volume;
                h.originalMuteA=a.audio.muted; h.originalMuteB=b.audio.muted;
                h.phase++;
            } else if (h.phase===1 && gain.canChoose) {
                if (!h.check(!cord.selected && !!cord.run && cord.opacity===1,"unselected Empress stays parked and opaque")) return;
                if (!h.check(!gain.ticket && mute && !mute.available && fader && !fader.enabledSlider,
                        "not auto matched; no writes")) return;
                const upper = h.find(deck.contentItem,"mediaDeckEmpressAudioRail");
                const star = h.find(deck.contentItem,"mediaDeckMiniStarKey");
                const hush = h.find(mute,"mediaDeckHushMuteArtwork");
                if (!h.check(!h.find(upper,"mediaDeckEmpressAudio_choose")
                        && !h.find(upper,"mediaDeckEmpressAudio_volume")
                        && !h.find(upper,"mediaDeckEmpressAudio_mute"),
                        "screen no longer duplicates the lower keys")) return;
                if (!h.check(mute.parent === gain && star && mute.width > star.width
                        && mute.height === mute.width && mute.x + mute.width + 4 === fader.x
                        && hush?.symbol === "hush",
                        "enlarged circular hush key sits to the left of the volume slider")) return;
                if (!h.check(choose && choose.moldedInkStates && choose.available
                        && Math.abs(choose.mapToItem(fader,0,choose.height/2).y-fader.height/2)<0.6,
                        "molded lower chooser is vertically centered on the volume rail")) return;
                h.click(mute);
                h.click(choose);
                h.phase++;
            } else if (h.phase===2 && gain.pick(a)) {
                h.phase++;
            } else if (h.phase===3 && gain.chosen===a) {
                deck.sideMixerOpen=true;
                if (!deck.mixerControlsReady) return;
                const emp=h.find(deck.contentItem,"mediaDeckPx6TopInputPlug_0");
                if (!h.check(cord.inputSlot===4 && cord.targetPlugName==="mediaDeckPx6TopInputPlug_0"
                        && !!cord.run && cord.mixerExposed && emp
                        && cord.mixerJack===emp && cord.socketId==="receiver:send-3"
                        && cord.targetSocketId==="px6:emp-control",
                        "verified Empress stream joins the exposed EMP plug")) return;
                if (!h.check(a.audio.volume===h.originalA && b.audio.volume===h.originalB
                        && a.audio.muted===h.originalMuteA && b.audio.muted===h.originalMuteB, "writes on selection")) return;
                h.serial=String(a.properties["object.serial"]);
                if (!h.check(fader.enabledSlider && mute.available && Qt.colorEqual(h.find(mute,"mediaDeckHushMuteArtwork").ink, Shared.Colors.green) && Qt.colorEqual(mute.idleBorderColor, Shared.Colors.green), "lower fader and hush become interactive")) return;
                const track=h.find(fader,"selectorHorizontalTrack");
                if (!h.check(track && track.width>24, "native horizontal track missing")) return;
                input.mousePress(track,track.width-2,track.height/2);
                input.mouseMove(track,track.width*0.4,track.height/2,20,Qt.LeftButton);
                input.mouseRelease(track,track.width*0.4,track.height/2);
                h.phase++;
            } else if (h.phase===4 && a.audio.volume>0.25 && a.audio.volume<0.58) {
                h.observedA=a.audio.volume;
                if (!h.check(b.audio.volume===h.originalB, "second stream volume changed")) return;
                if (!h.clickHush(mute)) return;
                h.phase++;
            } else if (h.phase===5 && a.audio.muted!==h.originalMuteA) {
                if (!h.check(b.audio.muted===h.originalMuteB && mute.selected
                        && Qt.colorEqual(h.find(mute,"mediaDeckHushMuteArtwork").ink, Shared.Colors.red),
                        "only target is muted and the released hush key stays red")) return;
                const emp = h.find(deck.contentItem, "mediaDeckPx6TopInputPlug_0");
                const collar = h.find(emp, "mediaDeckFixedJackCollar");
                if (!collar || collar.levelLight !== "muted") return;
                if (!h.check(Qt.colorEqual(collar.statusLamp, Shared.Colors.red),
                        "verified muted Empress socket glows red")) return;
                const receiverSend = h.find(deck.contentItem, "mediaDeckReceiverFixedSocket_6");
                if (!h.check(receiverSend?.levelLight === "idle" && receiverSend.statusLamp.a === 0,
                        "visual-only Receiver EMP send never claims audio")) return;
                if (!h.clickHush(mute)) return;
                h.phase++;
            } else if (h.phase===6 && a.audio.muted===h.originalMuteA) {
                if (!h.check(!mute.selected && Qt.colorEqual(h.find(mute,"mediaDeckHushMuteArtwork").ink, Shared.Colors.green), "unmuted hush key returns green")) return;
                const track=h.find(fader,"selectorHorizontalTrack");
                input.mousePress(track,track.width*0.8,track.height/2);
                if (!h.check(fader.stepGestureActive, "new volume gesture did not start")) return;
                switchTrack.exec(["/usr/bin/busctl","--user","call","org.mpris.MediaPlayer2.HifiFixture",
                                  "/org/mpris/MediaPlayer2","org.postapollo.EmpressFixture","SwitchTrack"]);
                h.phase++;
            } else if (h.phase===7 && !gain.ticket) {
                if (!h.check(!cord.selected && !!cord.run && cord.opacity===1,"outdated ticket leaves an opaque physical cable")) return;
                const track=h.find(fader,"selectorHorizontalTrack");
                input.mouseRelease(track,track.width*0.8,track.height/2);
                if (!h.check(!gain.setGain(19) && !gain.toggleMute() && a.audio.volume===h.observedA
                        && !fader.stepGestureActive && b.audio.volume===h.originalB
                        && b.audio.muted===h.originalMuteB, "stale track target wrote")) return;
                h.click(choose);
                h.phase++;
            } else if (h.phase===8 && gain.pick(a)) {
                h.phase++;
            } else if (h.phase===9 && gain.chosen===a) {
                console.info("EMPRESS_UI_WAIT_REMOVE");
                h.phase++;
            } else if (h.phase===10 && !a && b) {
                if (!h.check(!cord.selected && !!cord.run && cord.opacity===1,"retired stream leaves the cord parked and opaque")) return;
                if (!h.check(!gain.ticket && !gain.setGain(12) && !gain.toggleMute(), "retired stream wrote")) return;
                console.info("EMPRESS_UI_WAIT_REPLACE");
                h.phase++;
            } else if (h.phase===11 && a && a.ready && a.audio && b) {
                if (!h.check(String(a.properties["object.serial"])!==h.serial && !gain.ticket
                        && !gain.setGain(16) && !gain.toggleMute()
                        && b.audio.volume===h.originalB && b.audio.muted===h.originalMuteB, "replacement inherited ticket")) return;
                console.info("EMPRESS_UI_NATIVE_PASS");
                Qt.quit();
            }
        }
    }
}
