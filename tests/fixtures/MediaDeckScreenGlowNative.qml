// Mount only in a private generated Wayland session. No input or playback.
import QtQuick
import QtTest
import Quickshell
import qs.components as Components
import "widgets"

ShellRoot {
    id: h
    property int step: 0
    property string renderedFacetMode: ""
    property string testedCastMode: ""
    property string testedFaceMode: ""
    property bool capturing: false
    property bool dispatchingFixture: false
    property var disabledGlows: []
    property string baselineGeometry: ""
    MediaDeckW { id: deck; menuOpen: false }
    TestCase { id: keyInput; when: false }
    FontMetrics { id: resultsMeasure }

    function require(ok, label) {
        if (!ok) { console.error("HIFI_SCREEN_GLOW_FAIL " + label); Qt.exit(1); }
        return ok;
    }
    function find(item, name) {
        if (item.objectName === name) return item;
        for (const child of item.children || []) {
            const target = find(child, name);
            if (target) return target;
        }
        return null;
    }
    function labels(item) {
        let matches = item.glowInViewport !== undefined ? [item] : [];
        for (const child of item.children || [])
            matches = matches.concat(labels(child));
        return matches;
    }
    function active(item) {
        return find(item, "mediaDeckScreenTextHashGlow");
    }
    function rect(item, frame) {
        const pos = item.mapToItem(frame, 0, 0);
        return [Math.round(pos.x),Math.round(pos.y),Math.round(item.width),Math.round(item.height)].join(" ");
    }
    function save(frame, suffix) {
        capturing = true;
        if (!frame.grabToImage(image => {
            if (!h.require(image.saveToFile(Quickshell.env("HIFI_SCREEN_GLOW_OUT") + "/" + suffix + ".png"),
                    "render file " + suffix)) return;
            h.step++;
            h.capturing = false;
        })) require(false, "unable to render " + suffix);
    }
    Component.onCompleted: {
        deck.hubMediaController.polling = false;
        deck.hubMediaController.snapshot = {
            session:{state:"pause",ownedByController:false},
            loaded:{ref:{source:"radio-browser"},item:{title:"NATIVE FIXTURE"}},
            browse:{source:"local-mpd",items:Array.from({length:60}, (_,i) => ({
                title:"FIXTURE TRACK " + i, artist:"TEST PERFORMER",
                ref:{source:"local-mpd",kind:"track",id:"fixture-" + i}
            }))}
        };
        deck.menuOpen = true;
    }
    Timer {
        interval: 140
        running: true
        repeat: true
        onTriggered: {
            if (h.capturing || h.dispatchingFixture || !deck.visible) return;
            // QtTest pumps events while synthesizing input. Never run a
            // second fixture step while a pointer grab is still under test.
            h.dispatchingFixture = true;
            try {
            const frame = h.find(deck.contentItem, "mediaDeckHousingFrame");
            const display = h.find(deck.contentItem, "mediaDeckMainScreenPocket");
            const cassette = h.find(deck.contentItem, "mediaDeckCassetteScreenPocket");
            const track = h.find(deck.contentItem, "mediaDeckDisplayTrack");
            if (!frame || !display || !cassette || !track) return;
            const displayInk = h.labels(display);
            const cassetteInk = h.labels(cassette);
            const header = cassetteInk.find(item => item.text === "CASSETTE BAY");
            const rows = displayInk.filter(item => item.text.includes("FIXTURE TRACK"));
            const mainWash = h.find(display, "mediaDeckGlassWash");
            const cassetteWash = h.find(cassette, "mediaDeckGlassWash");
            if (!h.require(mainWash && cassetteWash && mainWash.clip && cassetteWash.clip,
                    "one clipped wash on each live glass face")) return;
            const washes = [mainWash,cassetteWash].map(item => h.find(item,"mediaDeckGlassWashHash"));
            const mode = deck.transportMode;
            switch (h.step) {
            case 0:
                if (!h.require(rows.length === 60 && rows.filter(item => h.active(item)).length > 0
                    && rows.filter(item => h.active(item)).length < 30
                    && h.active(rows[0]) && !h.active(rows[59]), "no hidden row mask")) return;
                deck.browseIndex = 59;
                h.step++;
                return;
            case 1:
                if (!h.require(!h.active(rows[0]) && h.active(rows[59]), "row mask follows scroll")) return;
                h.step++;
                return;
            case 2:
            case 5: {
                if (!h.require(header && h.active(header) && h.active(track) && track.font.pixelSize === 12
                    && track.elide === Text.ElideRight && Qt.colorEqual(track.color, Components.Colors.white)
                    && Qt.colorEqual(h.active(track).color, Components.Colors.cyan)
                    && h.active(track).radius === Components.VisualLanguage.textHashRadius
                    && h.active(track).samples === Components.VisualLanguage.textHashSamples
                    && h.active(track).opacity === Components.VisualLanguage.textHashOpacity,
                    "canonical hash glow and unchanged ink in " + mode)) return;
                if (!h.require(h.step === 2 ? track.text.includes("NATIVE FIXTURE")
                        : track.text === "NO EXTERNAL PLAYER" && !rows.some(item => h.active(item)),
                        "actual mode text and hidden rows")) return;
                if (!h.require(!h.active(h.find(deck.contentItem,"mediaDeckTransportGrid")), "no new exterior glow")) return;
                if (!h.require(washes.every(w => w && w.visible && w.sourceAttached
                        && w.radius === Components.VisualLanguage.textHashRadius
                        && w.samples === Components.VisualLanguage.textHashSamples),
                        "both face masks use the shared hash falloff")) return;
                console.info("HIFI_GLASS_PIXEL_RECTS", mode, h.rect(mainWash,frame), h.rect(cassetteWash,frame));
                const seek = h.find(deck.contentItem,"mediaDeckSeekBar");
                const screenSeek = h.find(display,"mediaDeckScreenSeekReadout");
                const key = h.find(deck.contentItem,"mediaDeckTransportKey_rewind5");
                const cap = key && h.find(key,"mediaDeckTransportInsetCap");
                const socket = key && h.find(key,"mediaDeckTransportSocket");
                const glyph = key && h.find(key,"mediaDeckTransportGlyph");
                const badge = key && h.find(key,"mediaDeckTransportSeekBadge");
                const socketWall = key && h.find(key,"mediaDeckTransportSocketWall");
                const socketLip = key && h.find(key,"mediaDeckTransportSocketLip");
                const seamGlow = key && h.find(key,"mediaDeckTransportSocketLipGlow");
                if (!h.require(seek && screenSeek && screenSeek.text === seek.readout
                        && !h.find(seek,"mediaDeckSeekReadout").visible
                        && key && !key.available && key.compactUnpowered && cap && socket
                        && cap.x === 3 && cap.y === 2 && cap.width < socket.width
                        && Qt.colorEqual(cap.color, key.compactCapColor)
                        && !Qt.colorEqual(cap.color, socket.color)
                        && Qt.colorEqual(socket.edgeInk, Qt.darker(key.compactMaterial.recess, 1.7))
                        && glyph && badge && glyph.engravedDepth > 2 && glyph.engravedLip.a <= 0.33
                        && badge.text === "5s" && Qt.colorEqual(badge.color, glyph.ink)
                        && Qt.colorEqual(glyph.ink, Components.Colors.black),
                        "seek text in screen and raised unavailable key has a deep unlit engraving")) return;
                const scale = h.find(seek,"mediaDeckSeekScale");
                const forward = h.find(deck.contentItem,"mediaDeckTransportKey_forward5");
                const otherCap = h.find(forward,"mediaDeckTransportInsetCap");
                const seekCenter = scale && scale.mapToItem(frame, scale.width/2, scale.height/2);
                const rewindCenter = cap.mapToItem(frame, cap.width/2, cap.height/2);
                const forwardCenter = otherCap && otherCap.mapToItem(frame, otherCap.width/2, otherCap.height/2);
                const rewindGap = scale && scale.mapToItem(frame,0,0).x - key.mapToItem(frame,key.width,0).x;
                const forwardGap = scale && forward && forward.mapToItem(frame,0,0).x - scale.mapToItem(frame,scale.width,0).x;
                if (!h.require(seekCenter && forwardCenter && scale.height === key.height-12
                        && Math.abs(seekCenter.y-rewindCenter.y) <= .6
                        && Math.abs(seekCenter.y-forwardCenter.y) <= .6
                        && rewindGap >= 5 && Math.abs(rewindGap-forwardGap)<=.5,
                        "slim seek strip centers between both resting transport cap faces")) return;
                const engraved = h.find(deck.contentItem,"mediaDeckEngravedLoadReminder");
                const streamFooter = h.find(deck.contentItem,"mediaDeckStreamFooter");
                const gain = h.find(deck.contentItem,"mediaDeckOwnedGain");
                if (!h.require(engraved && streamFooter && gain
                        && engraved.visible === (mode === "mpd") && streamFooter.visible === (mode === "mpris")
                        && engraved.text === (["local-mpd","radio-browser"].includes(deck.catalogSource)
                            ? "A SELECT + LOAD  /  X SELECT" : "SELECT ≠ LOAD ≠ PLAY")
                        && engraved.outerStrength === 0
                        && engraved.y + engraved.height === streamFooter.y + streamFooter.height + 3
                        && engraved.mapToItem(frame,0,0).y >= gain.mapToItem(frame,0,gain.height).y
                        && engraved.mapToItem(frame,0,engraved.height).y < frame.height,
                        "only the engraved MPD reminder moves down, clear of gain and remaining within the face")) return;
                const shade = h.find(key,"mediaDeckTransportPressedShade");
                const rim = h.find(key,"mediaDeckTransportRimSpill");
                const halo = h.find(key,"mediaDeckTransportArtworkHalo");
                const idleGlow = h.find(key,"mediaDeckTransportIdleIconGlow");
                if (!h.require(shade && rim && halo && idleGlow, "mounted transport lighting layers")) return;
                if (!h.require(socketWall && socketWall.visible && socketLip, "solid socket wall is painted")) return;
                const socketColor = socket.color;
                const socketEdge = socket.edgeInk;
                const socketStroke = socket.edgeWidth;
                const socketWallHeight = socketWall.height;
                const socketLipRest = socketLip.opacity;
                const sameSocket = () => Qt.colorEqual(socket.color, socketColor)
                    && Qt.colorEqual(socket.edgeInk, socketEdge) && socket.edgeWidth === socketStroke
                    && socketWall.visible && socketWall.height === socketWallHeight;
                const downX = key.width / 2;
                const downY = key.height / 2;
                keyInput.mousePress(key, downX, downY);
                const inactive = !key.pressed && cap.y === 2 && !shade.visible
                    && !rim.active && !halo.requestedVisible && !idleGlow.active && seamGlow && !seamGlow.visible;
                keyInput.mouseRelease(key, -10, -10);
                if (!h.require(inactive, "unavailable transport is inert and unlit")) return;
                // Exercise the actual pointer path, with no audio ownership.
                // Release outside the hit target so this never invokes playback.
                key.enabled = true;
                key.available = true;
                keyInput.mouseMove(key, -10, -10);
                const restHeight = cap.height;
                // The seek controls now use semantic idle accents. Rewind
                // keeps its yellow engraving and soft halo, not a second glow.
                const softIdle = key.restingAccent && !idleGlow.active && halo.requestedVisible
                    && halo.radius === Components.VisualLanguage.actionContentGlowRadius
                    && halo.samples === Components.VisualLanguage.actionContentGlowSamples
                    && halo.opacity === Components.VisualLanguage.actionContentIdleOpacity
                    && Qt.colorEqual(halo.color, Components.Colors.yellow)
                    && Qt.colorEqual(glyph.ink, Components.Colors.yellow)
                    && !rim.active && !seamGlow.visible;
                const appearsEnabled = !key.compactUnpowered && cap.x === 3 && cap.y === 2
                    && Qt.colorEqual(cap.color, key.compactCapColor)
                    && sameSocket() && (key.hovered || socketLip.opacity === socketLipRest);
                keyInput.mouseMove(key, downX, downY);
                const softHover = key.hovered && !idleGlow.active
                    && halo.opacity === Components.VisualLanguage.actionContentHoverOpacity && seamGlow.visible && seamGlow.height === 4
                    && seamGlow.y === socketLip.y + socketLip.height && seamGlow.strength < 0.3
                    && Qt.colorEqual(seamGlow.ink, Components.Colors.yellow)
                    && Qt.colorEqual(socketLip.color, Components.Colors.yellow);
                keyInput.mousePress(key, downX, downY);
                console.info("HIFI_TRANSPORT_HELD", mode, appearsEnabled, key.pressed, key.hovered, cap.y, cap.height, restHeight, shade.visible, shade.opacity, rim.active, halo.requestedVisible, halo.color, glyph.ink);
                const held = key.pressed && cap.y === 6 && cap.height === restHeight && sameSocket()
                    && shade.visible && shade.opacity === 0.34 && rim.active
                    && halo.requestedVisible && halo.opacity === Components.VisualLanguage.actionContentPressedOpacity
                    && Qt.colorEqual(halo.color, Components.Colors.magenta)
                    && !idleGlow.active && seamGlow.visible && seamGlow.strength < 0.3
                    && Qt.colorEqual(seamGlow.ink, Components.Colors.magenta)
                    && Qt.colorEqual(glyph.ink, Components.Colors.black);
                keyInput.mouseRelease(key, -10, -10);
                keyInput.mouseMove(key, -10, -10);
                console.info("HIFI_TRANSPORT_RELEASED", mode, key.pressed, key.hovered, cap.y, cap.height, shade.visible, rim.active, halo.requestedVisible, glyph.ink);
                const released = !key.pressed && cap.y === 2 && cap.height === restHeight && sameSocket()
                    && !shade.visible && rim.active === key.hovered
                    && halo.requestedVisible && !idleGlow.active
                    && Qt.colorEqual(halo.color, Components.Colors.yellow)
                    && Qt.colorEqual(glyph.ink, Components.Colors.yellow);
                key.available = Qt.binding(() => key.canControl);
                key.enabled = Qt.binding(() => key.canControl);
                if (!h.require(appearsEnabled && softIdle && softHover && held && released && !key.canControl
                        && !rim.active && !halo.requestedVisible && !idleGlow.active && !seamGlow.visible,
                        "actual enabled press sinks four pixels, shades and lights; release restores")) return;
                console.info("HIFI_TRANSPORT_IDLE_ICON_GLOW_PASS", mode, frame.width);
                console.info("HIFI_TRANSPORT_SEAM_GLOW_PASS", mode, frame.width);
                console.info("HIFI_TRANSPORT_TOP_TRAVEL_PASS", mode, frame.width);
                console.info("HIFI_TRANSPORT_MATCHING_SOCKET_PASS", mode, frame.width, socketStroke, socketWallHeight);
                for (const [action, tone] of [["play", Components.Colors.omnitrix],
                                                ["pause", Components.Colors.yellow],
                                                ["stop", Components.Colors.red],
                                                ["next", Components.Colors.white]]) {
                    const key = h.find(deck.contentItem,"mediaDeckTransportKey_" + action);
                    const halo = key ? h.find(key,"mediaDeckTransportArtworkHalo") : null;
                    if (!h.require(key && halo, "native transport mounted: " + action)) return;
                    // The independent Radio fixture can make Play available.
                    // Exercise both visual states regardless of loaded fixture state.
                    key.available = false;
                    if (!h.require(!halo.requestedVisible,
                                   "unavailable key emits no light: " + action)) return;
                    key.available = true;
                    const accented = action !== "next";
                    if (!h.require(Qt.colorEqual(key.compactInk,tone) && halo.requestedVisible === accented
                            && (!accented || Qt.colorEqual(halo.color,tone)),
                            "resting engraved transport ink only: " + action)) return;
                    key.available = Qt.binding(() => key.canControl);
                }
                const headerKey = h.find(deck.contentItem, "managedHeaderSoul");
                const headerCap = headerKey && h.find(headerKey, "moldedActionKeyFace");
                if (!h.require(headerCap && ["previous", "play", "stop", "pause", "next", "rewind5", "forward5"].every(action => {
                    const item = h.find(deck.contentItem, "mediaDeckTransportKey_" + action);
                    if (!item) return false;
                    const face = h.find(item, "mediaDeckTransportInsetCap");
                    const shadow = face && h.find(face, "mediaDeckTransportInnerBottomShadow");
                    if (!shadow || shadow.y !== face.height - 4.5 || shadow.height !== 2) return false;
                    const expected = headerCap.color;
                    const painted = item.compactCapColor;
                    const left = face && h.find(face, "mediaDeckCapLeftShadow");
                    const right = face && h.find(face, "mediaDeckCapRightHighlight");
                    const edgesFit = left && right && left.x === 2 && right.x === face.width - 3
                            && left.y === Math.ceil(face.height / 2)
                            && left.y + left.height === face.height - 4
                            && left.gradient.stops[0].color.a === 0 && left.gradient.stops[2].color.a > 0
                            && right.gradient.stops[0].color.a > 0 && right.gradient.stops[2].color.a === 0
                            && right.y + right.height === Math.floor(face.height / 2)
                            && Qt.colorEqual(left.bevelInk, Components.Colors.black)
                            && Qt.colorEqual(right.bevelInk, headerKey.plasticMaterial.highlight);
                    return face && edgesFit && Qt.colorEqual(item.compactCapColor, expected)
                        && Qt.colorEqual(face.color, painted);
                }), "all transport caps match the header plastic and share the same bevels")) return;
                for (const [action, ink, glow, leading] of [["forward5", Components.Colors.green, Components.Colors.omnitrix, true],
                        ["rewind5", Components.Colors.yellow, Components.Colors.yellow, false]]) {
                    const skip = h.find(deck.contentItem,"mediaDeckTransportKey_" + action);
                    const badge = h.find(skip,"mediaDeckTransportSeekBadge");
                    const arrow = h.find(skip,"mediaDeckTransportGlyph");
                    const halo = h.find(skip,"mediaDeckTransportArtworkHalo");
                    skip.available = false;
                    const dark = !halo.requestedVisible;
                    skip.available = true;
                    const badgeInk = badge.parent.seekBadgeInk;
                    const edge = badge.parent.seekArrowEdge;
                    const gap = leading ? edge - (badge.x + badgeInk.x + badgeInk.width)
                                        : badge.x + badgeInk.x - edge;
                    if (!h.require(dark && badge && arrow && badge.text === "5s" && Math.abs(gap - 1.5) < 0.01
                            && (badge.x + badge.width/2 < arrow.x + arrow.width/2) === leading
                            && Qt.colorEqual(skip.compactInk, ink)
                            && halo.requestedVisible && Qt.colorEqual(halo.color, glow),
                            "five-second badge order, engraving and separate resting halo")) return;
                    skip.available = Qt.binding(() => skip.canControl);
                }
                const modeRow = h.find(deck.contentItem,"mediaDeckModeRow");
                const searchRow = h.find(deck.contentItem,"mediaDeckSearchRow");
                const displayEnd = display.mapToItem(frame,0,display.height).y;
                const cassetteAt = cassette.mapToItem(frame,0,0);
                const cassetteEnd = cassetteAt.y + cassette.height;
                const modeAt = modeRow?.mapToItem(frame,0,0);
                if (!h.require(modeRow && searchRow && modeRow.y === 11
                        && searchRow.mapToItem(modeRow.parent,0,0).y === 49
                        && !h.find(deck.contentItem,"mediaDeckEngravedControls")
                        && display.mapToItem(frame,0,0).x === 14 && cassetteAt.x === 14
                        && display.width === frame.width-28 && cassette.width === frame.width-28
                        && display.height > 0 && cassette.height > 0
                        && cassetteAt.y - displayEnd === deck.sectionSpacing + 4
                        && modeAt.y - cassetteEnd === 14 + modeRow.y + deck.sectionSpacing
                            + deck.receiverBayHeight + deck.receiverBayGap
                        && frame.height === deck.chassisHeight && frame.height <= deck.screen.height,
                        "four extra pixels between the screens; Receiver and fitted controls stay inside the case")) return;
                console.info("HIFI_SCREEN_GAP_FOUR_PASS", mode, frame.width, frame.height,
                    h.rect(display,frame), h.rect(cassette,frame));
                const lamps = h.find(deck.contentItem,"mediaDeckBrowserViewLamps");
                const viewLamps = ["Source","Results","Now"].map(name => h.find(lamps,"mediaDeckBrowserLamp_"+name));
                if (!h.require(lamps && viewLamps.every(lamp => lamp && lamp.width===7 && lamp.height===15)
                        && lamps.mapToItem(modeRow,0,lamps.height).y===-2
                        && lamps.mapToItem(frame,0,0).y > cassette.mapToItem(frame,0,cassette.height).y
                        && lamps.width < modeRow.children[0].width
                        && viewLamps[0].mapToItem(modeRow,viewLamps[0].width/2,0).x < 0
                        && viewLamps[0].mapToItem(frame,viewLamps[0].width/2,0).x < display.mapToItem(frame,0,0).x
                        && lamps.mapToItem(modeRow,lamps.width,0).x < modeRow.children[0].width
                        && lamps.mapToItem(frame,0,0).x >= 8
                        && viewLamps.filter(lamp => lamp.lit).length === (mode==="mpd" ? 1 : 0)
                        && (mode!=="mpd" || viewLamps[deck.navigationZone].lit),
                        "three engraved status lights clear the mode key and follow the native view")) return;
                const diamond = h.find(deck.contentItem,"mediaDeckBrowserFaceDiamond");
                const thumbstick = h.find(deck.contentItem,"selectorJoystickSocketBacking");
                const view = h.find(deck.contentItem,"mediaDeckBrowserViewMetrics");
                if (!h.require(diamond && thumbstick && view && !view.visible && view.y > diamond.y + diamond.height
                        && diamond.width <= diamond.parent.width && !h.find(deck.contentItem,"mediaDeckNavigationDial"),
                        "four-key face and hidden registration fit beside the original thumbstick")) return;
                const rail = h.find(deck.contentItem,"mediaDeckTrackSelector");
                const stick = h.find(deck.contentItem,"mediaDeckTuningJoystick");
                const gap = rail ? diamond.mapToItem(rail,0,0).x - rail.width : -1;
                const viewKey = h.find(diamond,"mediaDeckBrowserViewKey");
                const edge = viewKey ? Math.max(diamond.width, viewKey.x + viewKey.width) : diamond.width;
                const right = stick ? -diamond.mapToItem(stick.parent,edge,0).x : -1;
                const centerOffset = Math.abs(diamond.mapToItem(thumbstick,0,diamond.height/2).y-thumbstick.height/2);
                const bevel = rail && h.find(rail,"plasticInsetOuterFacet");
                const railX = bevel ? bevel.mapToItem(frame,0,bevel.height/2).x : -1;
                const stickX = thumbstick.mapToItem(frame,thumbstick.width,thumbstick.height/2).x;
                const stickCenter = thumbstick.mapToItem(frame,thumbstick.width/2,thumbstick.height/2).x;
                const inputRight = stick.mapToItem(frame,stick.width,0).x;
                // #4455 keeps the old center registration, using the
                // original 60.5px backing radius as its mirror datum.
                const mirroredEdge = frame.width - railX;
                if (!h.require(railX > 0 && inputRight < frame.width && stick.width === 136
                        && thumbstick.width === 117 && thumbstick.height === 117
                        && Math.abs(stickCenter + 60.5 - mirroredEdge) <= 0.5
                        && stickX - stickCenter === 58.5 && Math.abs(stickX + 2 - mirroredEdge) <= 0.5,
                        "original center mirrors the rail, with backing exactly 2px inside and input clear")) return;
                console.info("HIFI_MIRRORED_OUTER_EDGES_PASS", mode, frame.width, railX, stickX, inputRight);
                const pager = h.find(deck.contentItem,"mediaDeckBrowserRadioPageKey");
                const grid = h.find(deck.contentItem,"mediaDeckTransportGrid");
                const xKey = h.find(diamond,"mediaDeckBrowserLoadKey");
                if (!h.require(pager && viewKey && xKey && pager.visible && !pager.available
                        && pager.mapToItem(diamond,0,0).x === xKey.x - 3
                        && pager.mapToItem(rail,0,0).x - rail.width >= 6
                        && pager.y === view.y + view.height + 3,
                        "NEXT 50 nudges left of X, clears Track and refuses input outside Radio"))
                    return;
                if (!h.require(gap >= 6 && gap <= 8 && right >= 6 && centerOffset <= 1
                        && pager && grid && pager.mapToItem(grid,0,pager.height).y < 0
                        && Math.abs(view.mapToItem(diamond,view.width/2,0).x-diamond.width/2) < 1,
                        "diamond sits closer to the track; clear of the rail and thumbstick")) return;
                console.info("HIFI_FACE_CLEARANCE_PASS", mode, frame.width, gap, right, centerOffset);
                if (h.testedFaceMode !== mode) {
                    const source = deck.catalogSource;
                    const controller = deck.headless;
                    const stored = controller.snapshot;
                    const zone = deck.navigationZone;
                    const keys = ["Select","Back","Load","View"].map(name =>
                        h.find(deck.contentItem,"mediaDeckBrowser" + name + "Key"));
                    if (!h.require(keys.every(key => !!key), "mounted face keys")) return;
                    const [selectKey, backKey, loadKey, cycleKey] = keys;
                    const results = h.find(view,"mediaDeckBrowserResultsMetric");
                    if (!h.require(results && !results.visible, "Results metrics are never painted")) return;
                    resultsMeasure.font = results.font;
                    const u = resultsMeasure.boundingRect("u");
                    const l = resultsMeasure.boundingRect("l");
                    const between = results.mapToItem(diamond, resultsMeasure.advanceWidth("Res")
                        + (u.x + u.width + resultsMeasure.advanceWidth("u") + l.x)/2, 0).x;
                    const circleClearance = Math.hypot(backKey.x + (backKey.width-selectKey.width)/2-selectKey.x,
                        backKey.y + (backKey.height-selectKey.height)/2-selectKey.y)
                        - (selectKey.width + backKey.width)/2;
                    if (!h.require(Math.abs(backKey.x + backKey.width/2 - (between + 4)) <= 0.5
                                && circleClearance >= 1
                                && cycleKey.y + cycleKey.height + 9 === backKey.y
                                && cycleKey.x >= selectKey.x + selectKey.width + 1
                                && loadKey.y + loadKey.height + 1 === selectKey.y
                                && selectKey.x === -2
                                && cycleKey.height > cycleKey.width && cycleKey.beanFacesLeft
                                && loadKey.width > loadKey.height && !loadKey.beanFacesLeft,
                            "Y stays fixed and B moves four right and five down from its registration")) return;
                    if (!h.require([selectKey, backKey].every(key => {
                            const socket = h.find(key,"moldedActionKeySocket");
                            const cap = h.find(key,"moldedActionKeyFace");
                            const shade = h.find(key,"moldedActionKeyPressedShade");
                            const top = h.find(key,"moldedActionKeyTopHighlight");
                            const arc = h.find(key,"moldedActionKeyTopArc");
                            return key.circularMoldedFace && key.radius === key.width/2
                                && key.containmentMask && !key.containmentMask.contains(Qt.point(1,1))
                                && key.containmentMask.contains(Qt.point(key.width/2,key.height/2))
                                && socket && socket.radius === socket.width/2 && socket.width === socket.height
                                && cap && cap.radius === cap.width/2 && cap.width === cap.height
                                && shade && shade.radius === cap.radius && top && !top.visible
                                && arc && arc.active && arc.item && arc.item.width === cap.width
                                && Qt.colorEqual(arc.item.ink, key.plasticMaterial.highlight)
                                && arc.item.strength === (key.available ? 0.54 : 0.27);
                        }), "round A/B use material arcs and round pointer bounds")) return;
                    if (!h.require([loadKey, cycleKey].every(key => {
                            const socket = h.find(key,"moldedBeanKeySocket");
                            const cap = h.find(key,"moldedBeanKeyFace");
                            return key.beanMoldedFace && socket && cap && key.containmentMask === socket
                                && !socket.contains(Qt.point(1,1))
                                && socket.contains(Qt.point(key.width/2,key.height/2));
                        }), "X/Y use painted shallow shoulders and their actual outline as the hit region")) return;
                    const searchKey = h.find(deck.contentItem,"mediaDeckSearchKey");
                    if (!h.require(searchKey && h.find(searchKey,"moldedActionKeyTopHighlight")
                        && !h.find(searchKey,"moldedActionKeyTopArc").active,
                        "ordinary Search keeps its straight top highlight"))
                        return;
                    const field = h.find(deck.contentItem,"mediaDeckSearchInput");
                    const writing = h.find(deck.contentItem,"mediaDeckSearchWritingCaret");
                    const searchGlass = h.find(deck.contentItem,"mediaDeckSearchGlass");
                    const searchHash = h.find(searchGlass,"mediaDeckGlassWashHash");
                    const screenHash = h.find(deck.contentItem,"mediaDeckGlassWashHash");
                    if (!h.require(searchGlass && searchGlass.active && searchGlass.item
                            && searchGlass.item.clip && searchGlass.parent === field.parent
                            && searchGlass.x > 0 && searchGlass.width < field.parent.width
                            && Qt.colorEqual(searchGlass.item.backing, Components.Colors.dark)
                            && searchHash && screenHash && searchHash.safeSource
                            && searchHash.samples === screenHash.samples
                            && searchHash.radius === screenHash.radius
                            && searchHash.opacity === screenHash.opacity
                            && Qt.colorEqual(searchHash.color, screenHash.color),
                            "search has the screen hash texture inside the recess and under the ink")) return;
                    if (!h.require(field && writing && !writing.visible && writing.input === field,
                            "private search mounts the shared insertion caret only on focus")) return;
                    if (mode === "mpd") {
                        keyInput.mouseClick(field, 8, field.height/2);
                        const previousQuery = field.text;
                        field.text = "Fixture";
                        field.cursorPosition = 2;
                        if (!h.require(writing.visible && writing.typingRecently
                                && writing.x === field.x + field.cursorRectangle.x-1,
                                "the shared writing caret follows the actual edit position")) return;
                        keyInput.mouseClick(field, 12, field.height/2);
                        if (!h.require(field.activeFocus && field.text === "Fixture",
                                "inside Search preserves focus and the query")) return;
                        const beforeOutside = deck.navigationZone;
                        keyInput.mouseClick(cycleKey, cycleKey.width/2, cycleKey.height/2);
                        if (!h.require(!field.activeFocus && !writing.visible
                                && field.text === "Fixture" && deck.navigationZone === (beforeOutside + 1) % 3,
                                "outside Y tap releases Search without submitting or consuming the Y action")) return;
                        console.info("HIFI_SEARCH_OUTSIDE_FOCUS_NATIVE_PASS", deck.panelWidth);
                        field.text = previousQuery;
                        deck.navigationZone = 1;
                        const neutral = thumbstick.mapToItem(stick,thumbstick.width/2,thumbstick.height/2);
                        const beforeWheel = deck.browseIndex;
                        keyInput.mouseWheel(stick, neutral.x, neutral.y, 0, 120);
                        if (!h.require(deck.browseIndex === beforeWheel - 1,
                                "wheel follows the shifted joystick at its physical center")) return;
                        deck.browseIndex = beforeWheel;
                        keyInput.mousePress(stick, neutral.x, neutral.y);
                        const grabbed = stick.dragging;
                        keyInput.mouseMove(stick, neutral.x, neutral.y + 42, 20, Qt.LeftButton);
                        const dragged = stick.dragging && stick.dy !== 0;
                        stick.cancel();
                        keyInput.mouseRelease(stick, neutral.x, neutral.y + 42);
                        if (!h.require(grabbed && dragged && !stick.dragging,
                                "shifted joystick keeps physical grab and drag")) return;
                        const staged = {source, kind:"track", id:"fictional-staged"};
                        const highlight = deck.highlightedItem.ref.id;
                        controller.snapshot = Object.assign({}, stored, {selection: staged});
                        if (!h.require(deck.browserLoadCandidate.id === staged.id && keys[2].available,
                                "Results prefers the staged item")) return;
                        const arc = h.find(selectKey,"moldedActionKeyTopArc");
                        const materialInk = arc.item.ink;
                        const materialStrength = arc.item.strength;
                        const arcPos = arc.mapToItem(selectKey,0,0).y;
                        const greenPair = () => Qt.colorEqual(selectKey.foregroundColor, Qt.lighter(Components.Colors.green, 1.35))
                            && Qt.colorEqual(selectKey.contentGlowColor, Components.Colors.omnitrix);
                        if (!h.require(greenPair() && selectKey.available, "available A idle engraving and halo hues")) return;
                        keyInput.mouseMove(selectKey,selectKey.width/2,selectKey.height/2);
                        const neutralHover = selectKey.hovered && greenPair() && Qt.colorEqual(arc.item.ink, materialInk)
                            && arc.item.strength === materialStrength;
                        keyInput.mousePress(selectKey,selectKey.width/2,selectKey.height/2);
                        const neutralPress = selectKey.pressed && Qt.colorEqual(selectKey.foregroundColor, Components.Colors.black)
                            && Qt.colorEqual(selectKey.contentGlowColor, Components.Colors.omnitrix)
                            && Qt.colorEqual(arc.item.ink, materialInk)
                            && arc.item.strength === materialStrength
                            && arc.mapToItem(selectKey,0,0).y === arcPos + selectKey.plasticTravel;
                        keyInput.mouseMove(selectKey,-10,-10);
                        keyInput.mouseRelease(selectKey,-10,-10);
                        if (!h.require(neutralHover && neutralPress && deck.navigationZone === 1,
                                "reflection follows cap travel without acquiring hover/press glow colors")) return;
                        keyInput.mouseClick(cycleKey, 1, 1);
                        if (!h.require(deck.navigationZone === 1, "blank shoulder corner cannot hit Y")) return;
                        keyInput.mouseClick(cycleKey, cycleKey.width/2, cycleKey.height/2);
                        const combined = ["local-mpd","radio-browser"].includes(source);
                        const cueKey = combined ? selectKey : loadKey;
                        const beforeHiddenAttempt = JSON.stringify([controller.snapshot?.loaded, controller.snapshot?.session]);
                        if (!h.require(deck.navigationZone === 2 && viewLamps[2].lit && !cueKey.available
                                && deck.browserLoadCandidate === null && deck.highlightedLoadCandidate === null,
                                "Now exposes neither a staged nor highlighted load target")) return;
                        // The old X LOAD key is now X SELECT in Library/Radio.
                        // Exercise both face controls without treating selection as playback.
                        let hiddenCue = false;
                        const observeCue = () => {
                            if (deck.pendingLoadController || ["load","play"].includes(controller.pendingAction))
                                hiddenCue = true;
                        };
                        deck.pendingLoadControllerChanged.connect(observeCue);
                        controller.pendingActionChanged.connect(observeCue);
                        try {
                            observeCue();
                            keyInput.mouseClick(selectKey,selectKey.width/2,selectKey.height/2);
                            keyInput.mouseClick(loadKey,loadKey.width/2,loadKey.height/2);
                            observeCue();
                        } finally {
                            controller.pendingActionChanged.disconnect(observeCue);
                            deck.pendingLoadControllerChanged.disconnect(observeCue);
                        }
                        if (!h.require(!hiddenCue && beforeHiddenAttempt ===
                                JSON.stringify([controller.snapshot?.loaded, controller.snapshot?.session]),
                                "Now face keys cannot load or play a hidden result")) return;
                        console.info("HIFI_NOW_NO_HIDDEN_CUE_PASS");
                        controller.snapshot = Object.assign({}, stored, {selection: staged});
                        keyInput.mouseClick(keys[1], keys[1].width/2, keys[1].height/2);
                        if (!h.require(deck.navigationZone === 1 && viewLamps[1].lit && deck.browserLoadCandidate.id === staged.id,
                                "Back returns to Results and preserves staging")) return;
                        controller.snapshot = Object.assign({}, stored, {selection: {source:"radio-browser", id:"fictional-stale"}});
                        if (!h.require(deck.browserLoadCandidate.id === highlight && keys[2].available,
                                "A stale selection from another source cannot load")) return;
                        keyInput.mouseClick(keys[1], keys[1].width/2, keys[1].height/2);
                        if (!h.require(deck.navigationZone === 0 && viewLamps[0].lit && deck.browserLoadCandidate === null
                                && !cueKey.available && deck.highlightedLoadCandidate === null && deck.catalogSource === source
                                && deck.pendingLoadController === null,
                                "Back preserves source and loading authority")) return;
                        controller.snapshot = stored;
                        deck.navigationZone = zone;
                    } else if (!h.require(keys.every(key => !key.available)
                            && Qt.colorEqual(selectKey.foregroundColor, Components.Colors.black)
                            && selectKey.effectiveContentGlowOpacity===0,
                            "Empress refuses local browser keys and A emits no light"))
                        return;
                    h.testedFaceMode = mode;
                    console.info("HIFI_BROWSER_FACE_REAL_DECK_PASS", mode, frame.width);
                }
                console.info("HIFI_POCKET_PIXEL_RECTS", mode, h.rect(display,frame), h.rect(cassette,frame));
                h.baselineGeometry = h.rect(track,frame) + "|" + h.rect(header,frame);
                console.info("HIFI_SCREEN_PIXEL_RECTS", mode, h.rect(track,frame), h.rect(header,frame));
                if (h.testedCastMode !== mode) {
                    const cast = h.find(deck.contentItem, "mediaDeckCastShadow").item;
                    if (!h.require(cast && cast.objectName === "mediaDeckContinuousCast"
                            && cast.corner > 0 && cast.cornerRise > 0, "one native cast field")) return;
                    h.capturing = true;
                    if (!h.require(deck.castTop === 9 && deck.castLeft === 18 && deck.castRight === 10
                            && deck.castBottom === 21, "all cast margins available")) return;
                    if (!h.require(deck.mask.x === frame.x && deck.mask.y === frame.y
                            && deck.mask.width === frame.width && deck.mask.height === frame.height,
                            "cast margins are excluded from input")) return;
                    // grabToImage samples the Canvas's local pixels before its
                    // Loader position/scale, not the deck root's frame position.
                    const castHull = cast.frame;
                    if (!h.require(castHull.x === deck.castLeft && castHull.y === frame.y
                            && castHull.width === frame.width
                            && castHull.height === deck.reservedReceiverChassisHeight,
                            "raw cast preserves the mounted frame size and Canvas-relative origin")) return;
                    console.info("HIFI_CAST_CUT", mode, cast.corner, cast.cornerRise, castHull.x, castHull.y,
                                 castHull.width, castHull.height);
                    if (!cast.grabToImage(image => {
                        const saved = image.saveToFile(Quickshell.env("HIFI_SCREEN_GLOW_OUT")
                                                    + "/" + mode + "-cast-contact.png");
                        h.require(saved, "save rendered contact shadow");
                        h.testedCastMode = mode;
                        h.capturing = false;
                    })) h.require(false, "grab shadow");
                    return;
                }
                if (h.renderedFacetMode !== mode) {
                    const facets = [display,cassette].map(p => h.find(p,"mediaDeckScreenRimFacets"));
                    if (!h.require(facets.every(facet => facet && facet.visible),
                                   "translucent facets on both screens")) return;
                    h.capturing = true;
                    for (const facet of facets) facet.visible = false;
                    if (!frame.grabToImage(image => {
                        for (const facet of facets) facet.visible = true;
                        const saved = image.saveToFile(Quickshell.env("HIFI_SCREEN_GLOW_OUT")
                                                    + "/" + mode + "-no-facets.png");
                        h.require(saved, "save both screen pockets before facets");
                        h.renderedFacetMode = mode;
                        h.capturing = false;
                    })) h.require(false, "grab before screen facets");
                    return;
                }
                h.save(frame, mode + "-on");
                return;
            }
            case 3:
            case 6:
                for (const w of washes) w.requestedVisible = false;
                h.step = h.step === 3 ? 30 : 60;
                return;
            case 30:
            case 60:
                if (!h.require(washes.every(w => !w.visible && !w.sourceAttached), "disabled masks release sources")) return;
                h.save(frame, mode + "-no-wash");
                return;
            case 31:
            case 61:
                for (const w of washes) w.requestedVisible = true;
                h.disabledGlows = displayInk.concat(cassetteInk).filter(item => h.active(item));
                for (const item of h.disabledGlows) item.glowInViewport = false;
                h.step = h.step === 31 ? 4 : 7;
                return;
            case 4:
            case 7:
                if (!h.require(h.disabledGlows.every(item => !h.active(item))
                        && h.baselineGeometry === h.rect(track,frame) + "|" + h.rect(header,frame),
                        "unchanged layout when halo is disabled")) return;
                h.save(frame, mode + "-off");
                if (h.step === 4) {
                    // Switch mode only after this asynchronous capture completes.
                    h.step = 40;
                } else h.step = 70;
                return;
            case 41:
                for (const item of h.disabledGlows) item.glowInViewport = true;
                deck.panelWidth = 360;
                deck.transportMode = "mpris";
                h.step = 5;
                return;
            case 71:
                console.info("HIFI_SCREEN_DEFAULT_GLOW_NATIVE_PASS");
                Qt.exit(0);
                return;
            }
            } finally {
                h.dispatchingFixture = false;
            }
        }
    }
    Timer { interval: 16000; running: true; onTriggered: h.require(false,"deadline") }
}
