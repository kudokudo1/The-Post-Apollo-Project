import QtQuick
import Quickshell
import "widgets"
import "components"
import HifiProof 1.0
ShellRoot {
    id: harness
    Probe { id: native }
    property int volumeRequests: 0
    property int phase: 0
    property int trackRequests: 0
    property int searches: 0
    readonly property var finish: Colors.forestPlastic("post-apollo-black")
    QtObject {
        id: browserDeck
        property var plasticMaterial: harness.finish
        property var browseItems: Array.from({length:8}, (_,i)=>({title:"Fixture " + i}))
        property int browseIndex: 3
        property int navigationZone: 1
        property string transportMode: "mpd"
        property string catalogSource: "local-mpd"
        property var highlightedItem: browseItems[browseIndex]
        property var tuningGroups: [0,1]
        property int tuningGroup: 0
        property string nextBrowseCursor: ""
        function highlightRow(value) { browseIndex = Math.max(0, Math.min(7,value)); harness.trackRequests++; }
        function searchLibrary() { harness.searches++; }
    }
    QtObject { id: fakeController; property bool busy: false; property var selection: null }
    QtObject {
        id: player
        property bool lengthSupported: true
        property bool positionSupported: true
        property bool canControl: true
        property bool canSeek: true
        property bool isPlaying: false
        property int uniqueId: 7
        property real length: 121
        property real position: 45
        property var metadata: ({"mpris:trackid": "/fixtures/TrackOne"})
    }
    function named(item, name) {
        if (item.objectName === name) return item;
        for (const x of item.children || []) {
            const hit=named(x,name); if (hit) return hit;
        }
        return null;
    }
    function verify(test, message) {
        if (!test) { console.error("HIFI_HORIZONTAL_FAIL " + message); Qt.quit(); return false; }
        return true;
    }
    Window {
        visible: true
        width: 550; height: 400; color: "#19151D"
        MediaDeckSeekBar { id: seek; x: 30; y: 45; width: 390; height: 38; exposed: true; externalMode: true; player: player }
        ApolloMixerHifiFader { id: gain; x: 30; y: 130; width: 390; height: 32; monitoring: false; horizontalPresentation: true }
        MediaDeckBrowserControls { id: browser; x: 15; y: 185; width: 425; height: 194; deckHost: browserDeck; controller: fakeController }
        ApolloMixerHifiFader { id: legacy; x: 450; y: 30; width: 50; height: 325; monitoring: false; horizontalPresentation: false }
    }
    function clearance(browser) {
        const button = named(browser, "mediaDeckSearchKey");
        const source = named(browser, "mediaDeckCatalogSourceKey");
        const bezel = named(browser, "mediaDeckSearchBezel");
        const inset = named(browser, "mediaDeckOuterSearchBevel");
        const outer = named(inset, "plasticInsetOuterFacet");
        const x = outer.mapToItem(button.parent, 0, 0).x;
        return bezel.x === 86 && bezel.width === browser.width-177
            && button.x === -2 && button.width === 79
            && source.x + source.width === browser.width + 2 && source.width === 84
            && x - (button.x + button.width) === 2
            && source.x - (x + outer.width) === 2;
    }
    Timer {
        interval: 150; running: true; repeat: true
        onTriggered: {
            const ss=named(seek,"mediaDeckSeekScale");
            const gs=named(gain,"hifi-owned-volume-fader");
            const vs=named(legacy,"hifi-owned-volume-fader");
            const st=named(ss,"selectorHorizontalTrack");
            const gt=named(gs,"selectorHorizontalTrack");
            const sth=named(ss,"selectorHorizontalThumb");
            const gh=named(gs,"selectorHorizontalThumb");
            const seekReadout=named(seek,"mediaDeckSeekReadout");
            const gainReadout=named(gain,"hifi-owned-refresh");
            const stencil = Quickshell.env("HIFI_INSET_PIXELS");
            const picker = named(browser,"mediaDeckTrackSelector");
            const query = named(browser,"mediaDeckSearchInput");
            if (phase === 0) {
                if (!verify(!named(ss,"selectorInsetPlasticFace") && !named(vs,"selectorInsetPlasticFace"), "no default engraving")) return;
                if (!verify(native.capture(seek,stencil + "/before.png"), "unengraved native paint")) return;
                seek.insetPlastic = harness.finish;
                gain.insetPlastic = harness.finish;
                phase++;
                return;
            }
            if (phase === 1) {
                if (!verify(named(ss,"selectorInsetHorizontalTrack") && named(gs,"selectorInsetHorizontalTrack")
                            && named(picker,"selectorInsetVerticalTrack") && named(browser,"mediaDeckSearchPlasticRecess")
                            && !named(vs,"selectorInsetPlasticFace"), "all requested grooves, no vertical mixer change")) return;
                if (!verify(native.capture(seek,stencil + "/after.png"), "engraved native paint")) return;
                const bevel = named(browser, "mediaDeckOuterSearchBevel");
                const bezel = named(browser, "mediaDeckSearchBezel");
                if (!verify(bevel && bezel.border.width === 0 && bevel.lipWidth === 1
                            && Qt.colorEqual(bevel.ink, Colors.magenta), "magenta search is engraved")) return;
                const rails = [ss, gs, picker].map(scale => named(scale, "selectorInsetRailBevel"));
                if (!verify(rails.every(rail => rail && rail.depth === bevel.depth && rail.depth === 5
                                && Qt.colorEqual(rail.seat, bevel.seat)
                                && Qt.colorEqual(rail.reflection, bevel.reflection)
                                && Qt.colorEqual(rail.ink, Colors.cyan))
                            && !named(vs,"selectorInsetRailBevel"), "same deeper material, match colors; mixer unchanged")) return;
                const facings = [bevel].concat(rails).map(inset => named(inset, "plasticInsetOuterFacet"));
                if (!verify(facings.every(facet => facet && facet.visible && facet.x === -2 && facet.y === -2
                                && facet.width === facet.parent.width + 4
                                && facet.height === facet.parent.height + 4
                                && Qt.colorEqual(facet.highlight, Qt.alpha(Colors.shelfPlastic.highlight, 0.44)))
                            && !named(vs, "plasticInsetOuterFacet"), "two-pixel screen-plastic reflection outside each cut")) return;
                if (!verify(clearance(browser), "two pixels clear of each full-size search key")) return;
                const joystick = named(browser, "mediaDeckTuningJoystick");
                const dialPlate = named(browser, "selectorDialFixedBackplate");
                const joystickPlate = named(joystick, "selectorJoystickSocketBacking");
                if (!verify(dialPlate && joystickPlate && Qt.colorEqual(dialPlate.color, joystickPlate.color),
                            "fixed dial and joystick backplates use the same paint")) return;
                const outline = named(joystick, "selectorJoystickExposedGrabOutline");
                const wash = named(joystick, "selectorJoystickGrabWash");
                if (!verify(bevel && bevel.width === bezel.width + 10 && bevel.height === bezel.height + 10
                            && outline && !outline.visible && !wash.visible, "outside bezel / no idle ring")) return;
                joystick.dragging = true;
                if (!verify(outline.visible && wash.visible && Qt.colorEqual(outline.border.color, Colors.orange)
                            && outline.border.width === 1 && outline.width === wash.width,
                            "pressed orange stroke follows center wash, not outer socket")) return;
                joystick.dragging = false;
                if (!verify(native.typeSearch(query) && browser.searchEditing && browser.queryText.toLowerCase() === "hi"
                            && searches === 1 && bevel.lipWidth === 2,"search focus, typing and Return")) return;
                const pickSlot = named(picker,"selectorInsetVerticalTrack");
                if (!verify(native.vertical(pickSlot) && browserDeck.browseIndex !== 3 && trackRequests > 0
                            && searches === 1, "track gesture: index=" + browserDeck.browseIndex
                                + " requests=" + trackRequests + " searches=" + searches
                                + " groove=" + pickSlot.width + "x" + pickSlot.height)) return;
                if (!verify(ss.nativeHorizontalStep && gs.nativeHorizontalStep
                   && !vs.nativeHorizontalStep && st.width>300 && gt.width>200
                   && sth.height>sth.width && gh.height>gh.width
                   && ss.enabledSlider && !gs.enabledSlider
                   && seekReadout.rotation===0 && seekReadout.text.includes("0:45 / 2:01")
                   && gainReadout.rotation===0, "mount or geometry")) return;
                if (!verify(native.pixels(sth) && native.pixels(gh),"paint")) return;
                if (!verify(native.drag(st,1,Math.round(st.width)-1) && player.position===120,"seek x drag")) return;
                if (!verify(native.drag(st,Math.round(st.width)-1,1) && player.position===0,"seek x reverse")) return;
                native.right(ss);
                if (!verify(player.position===1,"seek right key")) return;
                gs.enabledSlider = true; // Test FX/input only; bound owner stays disabled.
                gs.valueRequested.connect(value=>{ harness.volumeRequests++; gs.currentValue=value; });
                if (!verify(native.drag(gt,1,Math.round(gt.width)-1) && gs.currentValue===100 && volumeRequests===1,"gain x drag")) return;
                if (!verify(native.drag(gt,Math.round(gt.width)-1,1) && gs.currentValue===0 && volumeRequests===2,"gain x reverse")) return;
                native.right(gs);
                if (!verify(gs.currentValue===1 && volumeRequests===3 && gain.epoch==="" && gain.gain===-1,"gain key/no owner writes")) return;
                seek.width = 250; gain.width = 300; browser.width = 332;
                browser.queryText = "";
                phase++;
            } else {
                if (!verify(st.width<250 && gt.width<200 && sth.rotation===0 && gh.rotation===0,"compact dimensions")) return;
                if (!verify(named(ss,"selectorInsetRailBevel").width === ss.width
                        && named(gs,"selectorInsetRailBevel").width === gs.width,
                        "engraving follows compact tracks")) return;
                if (!verify(native.drag(st,1,Math.round(st.width)-1) && player.position===120,
                        "compact seek x drag")) return;
                if (!verify(native.drag(gt,1,Math.round(gt.width)-1) && gs.currentValue===100 && volumeRequests===4,
                        "compact gain x drag")) return;
                if (!verify(clearance(browser) && native.typeSearch(query)
                            && browser.queryText.toLowerCase() === "hi" && searches === 2,
                            "compact search still focuses, types and submits with two-pixel clearance")) return;
                console.info("HIFI_HORIZONTAL_NATIVE_PASS"); Qt.quit();
            }
        }
    }
}