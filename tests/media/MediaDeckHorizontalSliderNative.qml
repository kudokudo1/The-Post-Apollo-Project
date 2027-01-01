import QtQuick
import QtQuick.Shapes
import QtTest
import Quickshell
import "widgets"
import "components"
import HifiProof 1.0
ShellRoot {
    id: harness
    Probe { id: native }
    TestCase { id: fitInput; when: false }
    property int volumeRequests: 0
    property int phase: 0
    property int trackRequests: 0
    property int searches: 0
    property int selects: 0
    property int loads: 0
    property int sources: 0
    property int pages: 0
    readonly property var finish: Colors.forestPlastic("post-apollo-black")
    QtObject {
        id: browserDeck
        property var plasticMaterial: harness.finish
        property var browseItems: Array.from({length:8}, (_,i)=>({title:"Fixture " + i, ref: {source: "local-mpd", id: String(i)}}))
        property int browseIndex: 3
        property int navigationZone: 1
        property string transportMode: "mpd"
        property string catalogSource: "local-mpd"
        readonly property bool libraryFavoritesView: catalogSource === "library-favorites"
        property var highlightedItem: browseItems[browseIndex]
        property var tuningGroups: [0,1]
        property int tuningGroup: 0
        property string nextBrowseCursor: ""
        property bool weatherBrowserVisible: false
        property bool deckQueueOpen: false
        property string hifiEjectTicket: ""
        property string hifiEjectStatus: ""
        property int ejectRequests: 0
        function requestHifiEject(ticket) { if (hifiEjectTicket === ticket) ejectRequests++; }

        function toggleDeckQueue() { deckQueueOpen = !deckQueueOpen; }
        function highlightRow(value) { browseIndex = Math.max(0, Math.min(7,value)); harness.trackRequests++; }
        readonly property var browserLoadCandidate: navigationZone === 1 ? highlightedItem?.ref : null
        property var pendingLoadController: null
        function selectHighlighted() { harness.selects++; }
        readonly property var highlightedLoadCandidate: browserLoadCandidate
        function selectAndLoadHighlighted() { harness.loads++; return true; }
        function enterHighlighted() { harness.loads++; }
        function toggleCatalogSource() { catalogSource = "radio-browser"; harness.sources++; }
        function searchLibrary() { harness.searches++; }
        function nextRadioPage() { harness.pages++; }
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
        MediaDeckSeekBar { id: seek; gripColor: Colors.joystickFaceGray; facetedGrip: true; x: 30; y: 45; width: 390; height: 38; exposed: true; externalMode: true; player: player }
        ApolloMixerHifiFader { id: gain; levelLightColor: Colors.omnitrix; gripColor: Colors.joystickFaceGray; facetedGrip: true; x: 30; y: 130; width: 390; height: 32; monitoring: false; horizontalPresentation: true }
        MediaDeckBrowserControls { id: browser; roundFaceCapColor: Colors.shelfPlastic.base; searchKeyCenterX: -4.5; moldedKeys: true; x: 15; y: 185; width: 425; height: 194; deckHost: browserDeck; controller: fakeController }
        ApolloMixerHifiFader { id: legacy; x: 450; y: 30; width: 50; height: 325; monitoring: false; horizontalPresentation: false }
    }
    function clearance(browser) {
        const button = named(browser, "mediaDeckSearchKey");
        const source = named(browser, "mediaDeckCatalogSourceKey");
        const queue = named(browser, "mediaDeckQueueKey");
        const spare = named(browser, "mediaDeckSpareSquareKey");
        const bezel = named(browser, "mediaDeckSearchBezel");
        const inset = named(browser, "mediaDeckOuterSearchBevel");
        const outer = named(inset, "plasticInsetOuterFacet");
        const x = outer.mapToItem(button.parent, 0, 0).x;
        return button.parent.x === -6 && button.parent.height === 30
            && bezel.x === 28.5 && bezel.width === browser.width-151.5 && bezel.height === 30
            && button.x === -16.5 && button.y === -3
            && button.width === button.height && button.width === 36
            && button.x + button.width/2 + button.parent.x === browser.searchKeyCenterX && button.y + button.height/2 === 15
            && source.width === 36 && source.height === 36 && source.y === -3
            && queue.width === 36 && queue.height === 36
            && spare.visible && !spare.available && spare.width === 36 && spare.height === 36
            && spare.x + spare.width === browser.width + 2
            && queue.x - (source.x + source.width) === 4
            && spare.x - (queue.x + queue.width) === 4
            && x - (button.x + button.width) === 2
            && source.x - (x + outer.width) === 2;
    }
    function verifyModeArtwork() {
        const key = named(browser,"mediaDeckCatalogSourceKey");
        const art = named(key,"mediaDeckCatalogSourceArtwork");
        const star = named(key,"mediaDeckFavoriteModeArtwork");
        const mini = named(browser,"mediaDeckMiniStarArtwork");
        const prior = browserDeck.catalogSource;
        for (const [mode,name,icon] of [["local-mpd","Library","hifi-library-shelf.svg"],["radio-browser","Radio",""],
                ["youtube","YouTube","hifi-youtube-red.svg"],["favorites","Favorites",""],
                ["weather-radio","Weather","hifi-weather-sun.svg"]]) {
            browserDeck.catalogSource = mode;
            const favorite = mode === "favorites";
            if (!verify(key.modeName===name && key.label===name.charAt(0) && key.showLabel===(!icon && !favorite)
                    && star.visible===favorite && (!favorite || star.symbol===mini.symbol && Qt.colorEqual(star.ink,Colors.magenta))
                    && String(key.idleContentGlowColor)===String(favorite ? Colors.magenta : mode==="youtube" ? Colors.red : mode==="weather-radio" ? Colors.yellow : key.accentColor)
                    && (mode!=="youtube" || String(key.hoverContentGlowColor)===String(Colors.red)
                        && String(key.pressedContentGlowColor)===String(Colors.red))
                    && art.visible===!!icon && (!icon || (art.status===Image.Ready
                    && String(art.source).endsWith("/"+icon))),
                    "readable square mode face: "+mode)) return false;
        }
        browserDeck.catalogSource = "local-mpd";
        key.keyboardPressPaint = true;
        const libraryHeld = key.semanticHeld && key.deeperMoldedArtwork && key.moldedSemanticPress
            && String(art.source).endsWith("/hifi-library-shelf-pressed.svg")
            && Qt.colorEqual(key.plasticMaterial.base, Colors.dark)
            && Qt.colorEqual(key.pressedContentGlowColor, key.accentColor);
        key.keyboardPressPaint = false;
        if (!verify(libraryHeld && !key.semanticHeld && String(art.source).endsWith("/hifi-library-shelf.svg"),
                "Library engraving darkens when held and restores its colored shelf on release")) return false;
        browserDeck.catalogSource=prior;
        const queue = named(browser,"mediaDeckQueueKey");
        if (!verify(queue && queue.deeperMoldedArtwork
                    && key.deeperMoldedArtwork && native.activate(queue,false)
                    && browserDeck.deckQueueOpen && browserDeck.catalogSource===prior
                    && native.activate(queue,false) && !browserDeck.deckQueueOpen,
                    "engraved queue key opens and closes without changing source")) return false;
        const eject = named(browser,"mediaDeckSpareSquareKey");
        const glyph = named(eject,"mediaDeckEjectArtwork");
        const beforeEject = browserDeck.ejectRequests;
        if (!verify(glyph && glyph.symbol==="eject" && !eject.available
                && native.activate(eject,false) && browserDeck.ejectRequests===beforeEject,
                "engraved Eject refuses input without a verified ticket")) return false;
        browserDeck.hifiEjectTicket="11:22:33:44";
        if (!verify(eject.available && native.activate(eject,false)
                && browserDeck.ejectRequests===beforeEject+1, "Eject forwards exactly one verified ticket")) return false;
        browserDeck.hifiEjectTicket="";
        return true;
    }
    function verifySearchArtwork() {
        if (!verifyModeArtwork()) return false;
        const key = named(browser, "mediaDeckSearchKey");
        const art = named(key, "mediaDeckRemoteSearchArtwork");
        const edge = named(key, "mediaDeckSearchLensEdge");
        const previous = searches;
        const lip = named(key,"moldedActionLeftSocketLip");
        const source = named(browser,"mediaDeckCatalogSourceKey");
        if (!verify(lip && lip.visible && lip.x === 0 && lip.y === 2
                    && lip.width === 1 && lip.height === key.height - 2
                    && !named(source,"moldedActionLeftSocketLip").visible,
                    "search has a full outside left bevel with a break below the top stroke")) return false;
        if (!verify(art && art.status === Image.Ready && edge && edge.visible && edge.status === Image.Ready
                    && edge.x === art.x && edge.y === art.y && edge.width === art.width && edge.height === art.height
                    && !key.showLabel
                    && String(art.source).endsWith("/local-search-microscope.svg")
                    && String(edge.source).endsWith("/hifi-local-search-lens-edge.svg")
                    && art.width === 23 && art.height === 23
                    && Math.abs(art.x + art.width/2 - art.parent.width/2) <= 0.5
                    && Math.abs(art.y + art.height/2 - art.parent.height/2) <= 0.5,
                    "enlarged square artwork stays centered inside the molded microscope key")) return false;
        if (!verify(native.activate(key, false) && searches === previous + 1,
                    "clicking the microscope submits exactly one search")) return false;
        browserDeck.catalogSource = "radio-browser";
        if (!verify(key.available && String(art.source).endsWith("/remote-search-telescope.svg")
                    && String(edge.source).endsWith("/hifi-search-lens-edge.svg")
                    && native.activate(key, false) && searches === previous + 2,
                    "remote search uses telescope and submits exactly once")) return false;
        browserDeck.catalogSource = "library-favorites";
        native.activate(key, false);
        if (!verify(!key.available && !edge.visible
                    && String(art.source).endsWith("/local-search-microscope-inset.svg")
                    && searches === previous + 2,
                    "unavailable local search remains a microscope and cannot submit")) return false;
        browserDeck.catalogSource = "favorites";
        native.activate(key, false);
        if (!verify(!key.available && !edge.visible && art.opacity === 1 && art.status === Image.Ready
                    && String(art.source).endsWith("/remote-search-telescope-inset.svg")
                    && Qt.colorEqual(key.idleFillColor, Qt.darker(browser.plasticMaterial.base, 1.24))
                    && searches === previous + 2,
                    "unavailable search cannot submit")) return false;
        browserDeck.catalogSource = "local-mpd";
        searches = previous;
        return true;
    }
    function verifySeekPaint(scale, otherScale) {
        const fill = named(scale, "selectorHorizontalProgressFill");
        const halo = named(scale, "selectorHorizontalGrooveGlow");
        const lip = named(scale, "selectorInsetRailBevel");
        const tick = named(scale, "selectorHorizontalTick");
        const otherTick = named(otherScale, "selectorHorizontalTick");
        const otherFill = named(otherScale, "selectorHorizontalProgressFill");
        const otherHalo = named(otherScale, "selectorHorizontalGrooveGlow");
        const otherLip = named(otherScale, "selectorInsetRailBevel");
        return verify(fill && fill.visible && Qt.colorEqual(fill.color, Colors.magenta)
                    && halo && Qt.colorEqual(halo.color, Colors.magenta)
                    && lip && Qt.colorEqual(lip.ink, Colors.magenta)
                    && tick && Qt.colorEqual(tick.color, Colors.white)
                    && otherTick && Qt.colorEqual(otherTick.color, otherScale.railInk)
                    && otherFill && Qt.colorEqual(otherFill.color, Colors.omnitrix)
                    && otherLip && (otherScale.enabledSlider
                        ? otherFill.visible && otherHalo && Qt.colorEqual(otherHalo.color, Colors.omnitrix)
                            && Qt.colorEqual(otherLip.ink, Colors.omnitrix)
                        : !otherFill.visible && !otherHalo && Qt.colorEqual(otherLip.ink, harness.finish.edge)),
                    "seek stays magenta; powered Volume fill and glow are green; unpowered Volume is dark");
    }
    function verifyTrackHandle(rail, mixer) {
        const thumb = named(rail, "selectorHardwareThumb");
        const slot = named(rail,"selectorInsetVerticalTrack");
        const mixerThumb = named(mixer, "selectorHardwareThumb");
        return verify(thumb && slot && mixerThumb && thumb.scale === 1
                      && Math.abs(thumb.transform[0].xScale * thumb.width - 22) < 0.01
                      && Math.abs(thumb.transform[0].yScale * thumb.height - 36) < 0.01
                      && Math.abs(thumb.mapToItem(slot,0,0).y
                         - rail.verticalGripPositionFraction * (slot.height - 36)) < 0.01
                      && Qt.colorEqual(rail.handleColor, named(browser,"mediaDeckTuningJoystick").faceColor)
                      && Qt.colorEqual(thumb.color, rail.materialPigment(rail.handleColor))
                      && thumb.width === 28 && thumb.height === 52
                      && rail.handleTravel() === Math.max(0, slot.height - 52)
                      && thumb.gradient && named(thumb,"selectorVerticalGripFacets").visible
                      && mixerThumb.scale === 1 && !mixerThumb.gradient && Qt.colorEqual(mixer.handleColor, Colors.white),
                      "Track paints a 22x36 gray grip over the original travel; Mixer keeps its white grip");
    }
    function verifyWritingCaret(query) {
        const caret = named(browser,"mediaDeckSearchWritingCaret");
        if (!verify(caret && !caret.visible && caret.input === query,
                    "writing hand waits for editable search focus")) return false;
        const before = searches;
        if (!verify(native.typeSearch(query) && browser.searchEditing
                    && browser.queryText.toLowerCase() === "hi" && searches === before+1
                    && caret.visible && caret.typingRecently,
                    "the familiar writing cursor appears while typing and Return still searches once")) return false;
        const search = named(browser,"mediaDeckSearchKey");
        const face = named(search,"moldedActionKeyFace");
        const restingY = face.y;
        if (!verify(native.keyStage(query,Qt.Key_Return,true) && search.pressed
                    && face.y === restingY + 4 && searches === before+1
                    && native.keyStage(query,Qt.Key_Return,false)
                    && !search.pressed && face.y === restingY && searches === before+2,
                    "Enter physically moves the telescope four pixels and submits once on release")) return false;
        searches = before + 1; // Keep the surrounding single-search fixture count.
        const afterText = caret.x;
        query.cursorPosition = 0;
        if (!verify(caret.x < afterText && caret.x === query.x + query.cursorRectangle.x-1,
                    "writing hand tracks the actual insertion point")) return false;
        query.select(0,1);
        if (!verify(query.selectedText.toLowerCase() === "h" && caret.visible,
                    "search selection is still native")) return false;
        browserDeck.catalogSource = "favorites";
        if (!verify(query.readOnly && !caret.visible, "Favorites read-only field does not show a writing caret"))
            return false;
        browserDeck.catalogSource = "local-mpd";
        query.cursorPosition = query.text.length;
        return true;
    }
    FontMetrics { id: resultsMeasure }
    function verifyFaceKeys() {
        const a = named(browser, "mediaDeckBrowserSelectKey");
        const b = named(browser, "mediaDeckBrowserBackKey");
        const star = named(browser, "mediaDeckMiniStarKey");
        const eject = named(browser, "mediaDeckSpareSquareKey");
        if (!verify(star && !star.available && star.width === 22
                    && star.mapToItem(eject,0,0).x === eject.width + 3
                    && Qt.colorEqual(named(star,"mediaDeckMiniStarArtwork").ink,Colors.magenta),
                    "unavailable magenta star sits three pixels from Eject")) return false;
        const x = named(browser, "mediaDeckBrowserLoadKey");
        const y = named(browser, "mediaDeckBrowserViewKey");
        const results = named(browser, "mediaDeckBrowserResultsMetric");
        const source = named(browser, "mediaDeckCatalogSourceKey");
        const diamond = named(browser,"mediaDeckBrowserFaceDiamond");
        resultsMeasure.font = results.font;
        const start = resultsMeasure.advanceWidth("Res");
        const visibleU = resultsMeasure.boundingRect("u");
        const visibleL = resultsMeasure.boundingRect("l");
        const gapCenter = results.mapToItem(diamond, start +
            (visibleU.x + visibleU.width + resultsMeasure.advanceWidth("u") + visibleL.x)/2,0).x;
        const centers = Math.hypot(b.x + (b.width-a.width)/2-a.x,b.y + (b.height-a.height)/2-a.y);
        if (!verify(a && b && x && y && a.x === -2 && y.x >= a.x + a.width + 1
                && x.y + x.height === a.y - 1 && y.y + y.height === b.y - 9
                && y.height > y.width && y.x < b.x + b.width && y.x + y.width > b.x
                && Math.abs(b.x + b.width/2 - (gapCenter + 4)) <= 0.5
                && centers >= (a.width + b.width)/2 + 1
                && Math.abs(Math.pow(((a.circularCapDiameter - 8) / b.circularCapDiameter), 2) - 2.5) < 0.08,
                "Y stays fixed and B moves four right and five down from its registration")) return false;
        console.info("HIFI_UPRIGHT_Y_GEOMETRY", browser.width, y.width, y.height,
            b.x+b.width/2,gapCenter,b.y,centers-(a.width+b.width)/2);
        const picker = named(browser,"mediaDeckTrackSelector");
        const joystick = named(browser,"mediaDeckTuningJoystick");
        const legend = named(browser,"mediaDeckBrowserViewMetrics");
        const gap = diamond.mapToItem(picker,0,0).x-picker.width;
        const right = diamond.mapToItem(joystick.parent,Math.max(diamond.width,y.x+y.width),0).x;
        const socket = named(joystick,"selectorJoystickSocketBacking");
        const alignment = socket ? Math.abs(diamond.mapToItem(socket,0,diamond.height/2).y-socket.height/2) : 99;
        const railRim = named(picker,"plasticInsetOuterFacet");
        const railX = railRim.mapToItem(browser,0,0).x;
        const stickX = socket.mapToItem(browser,socket.width,0).x;
        const stickCenter = socket.mapToItem(browser,socket.width/2,0).x;
        // Mirror the real backing and the track bevel.
        const mirroredEdge = browser.width - railX;
        if (!verify(socket.width === 117 && socket.height === 117
                    && Math.abs(stickCenter + 58.5 - mirroredEdge) <= 0.5
                    && stickX - stickCenter === 58.5 && Math.abs(stickX - mirroredEdge) <= 0.5,
                    "painted backing mirrors the rail without resizing the socket")) return false;
        if (!verify(gap >= 6 && gap <= 8 && a.mapToItem(picker,0,0).x - picker.width >= 4 && right <= -6 && alignment < 1
                    && Math.abs(legend.mapToItem(diamond,legend.width/2,0).x - diamond.width/2) < 1,
                    "left-aligned diamond and legend clear the unchanged track and thumbstick")) return false;
        if (!verify([a,b].every(key => key.circularMoldedFace && key.containmentMask && key.width === key.height)
                && [x,y].every(key => key.beanMoldedFace && key.containmentMask
                    && key.containmentMask.contains(Qt.point(key.width/2,key.height/2)))
                && !x.beanFacesLeft && y.beanFacesLeft
                && x.containmentMask.contains(Qt.point(x.width/2, x.height * 0.74))
                && !x.containmentMask.contains(Qt.point(x.width/2, x.height * 0.92))
                && y.containmentMask.contains(Qt.point(y.width * 0.74, y.height/2))
                && !y.containmentMask.contains(Qt.point(y.width * 0.08, y.height/2))
                && Qt.colorEqual(a.idleForegroundColor, Qt.lighter(Colors.green, 1.35))
                && Qt.colorEqual(b.idleForegroundColor, Qt.lighter(Colors.red, 1.50))
                && [x,y].every(key => Qt.colorEqual(key.idleForegroundColor, key.idleContentGlowColor))
                && [a,b,x,y].every((key,i) => Qt.colorEqual(key.idleContentGlowColor,[Colors.omnitrix,Colors.red,Colors.cyan,Colors.yellow][i])
                    && Qt.colorEqual(key.idleFillColor, i === 0 ? Qt.tint(Colors.shelfPlastic.base, Qt.alpha(Colors.omnitrix, 0.92))
                        : i === 1 ? Qt.tint(Colors.shelfPlastic.base, Qt.alpha(Colors.red, 0.89)) : browser.plasticMaterial.base)
                    && Qt.colorEqual(key.plasticMaterial.highlight,browser.plasticMaterial.highlight))
                && [a,b].every(key => Qt.colorEqual(named(key,"moldedActionKeyFace").color,key.idleFillColor)
                    && !named(key,"moldedActionKeyBottomShadow").visible
                    && key.keepAvailableLabelInks && key.contentGlowIdleOpacity === 0.61),
                "shaped hit masks; brighter round cap engravings and no rectangular bottom strokes")) return false;
        for (const key of [a,b]) {
            const bevel = named(key,"moldedActionRoundSocketBevel");
            const outer = named(key,"moldedActionKeySocket");
            if (!verify(bevel && bevel.active && bevel.item && bevel.width === outer.width
                       && bevel.height === outer.height
                       && Qt.colorEqual(bevel.item.well,key.plasticMaterial.recess)
                       && Qt.colorEqual(bevel.item.edge,key.plasticMaterial.highlight),
                       "round A/B socket has a distinct non-glowing counter-shadow and lip")) return false;
        }
        if (!verify(!named(x,"moldedActionRoundSocketBevel") && !named(y,"moldedActionRoundSocketBevel"),
                    "X and Y keep their own bean socket paint")) return false;
        for (const key of [a,b]) {
            const cap = named(key,"moldedActionKeyFace");
            if (!verify(cap && cap.gradient && cap.gradient.stops.length === 4
                       && Qt.colorEqual(cap.gradient.stops[1].color,key.idleFillColor)
                       && !named(key,"moldedActionKeyBottomShadow").visible
                       && native.roundCapDepth(cap),
                       "round pigment has a real top-to-bottom rendered falloff with no dark tick")) return false;
        }
        for (const key of [a,b]) {
            const rim = named(key, "moldedActionRoundRimGlow");
            const spill = named(key, "moldedActionRoundRimSpill");
            const cap = named(key, "moldedActionKeyFace");
            if (!verify(rim && !rim.active && spill && !spill.active
                       && spill.width === cap.width + 8 && spill.height === cap.height + 8
                       && spill.x === cap.x - 4 && spill.y === cap.y - 4,
                       "inner and outer round rim lights stay off at rest")) return false;
        }
        const zoneBeforePress = browserDeck.navigationZone;
        browserDeck.navigationZone = 1;
        for (const key of [a,b]) {
            const cap = named(key,"moldedActionKeyFace");
            const semantic = () => {
                const dismiss = key.mediaBackHardware && key.pressed;
                const borderInk = dismiss ? Colors.magenta : key.idleContentGlowColor;
                const capInk = dismiss ? Qt.tint(key.idleFillColor, Qt.alpha(Colors.magenta, 0.36)) : key.idleFillColor;
                return Qt.colorEqual(key.contentGlowColor,key.idleContentGlowColor)
                    && Qt.colorEqual(cap.border.color,borderInk)
                    && key.effectiveContentGlowOpacity > 0
                    && Qt.colorEqual(cap.color,capInk)
                    && named(key,"moldedActionRoundRimGlow").active
                    && Qt.colorEqual(named(key,"moldedActionRoundRimGlow").item.tint,borderInk)
                    && named(key,"moldedActionRoundRimSpill").active
                    && Qt.colorEqual(named(key,"moldedActionRoundRimSpill").item.tint,key.idleContentGlowColor);
            };
            native.roundKeyStage(key,0);
            const hover = key.hovered && !key.pressed && semantic()
                && Qt.colorEqual(key.foregroundColor,key.idleForegroundColor);
            native.roundKeyStage(key,1);
            const pressed = key.pressed && semantic()
                && Qt.colorEqual(key.foregroundColor,Colors.black) && cap.y === 6;
            native.roundKeyStage(key,2);
            if (!verify(hover && pressed && !key.pressed && cap.y === 2
                       && !named(key,"moldedActionRoundRimGlow").active
                       && !named(key,"moldedActionRoundRimSpill").active
                       && Qt.colorEqual(key.foregroundColor,key.idleForegroundColor)
                       && Qt.colorEqual(cap.color,key.idleFillColor),
                       "select keeps its pigment; dismiss takes a magenta press tint with red content/outer spill")) return false;
        }
        browserDeck.navigationZone = zoneBeforePress;
        // Scan the filled socket from the exterior. Both facing shoulders
        // should cut in more than their opposite shoulders, despite rotation.
        function arcInset(key, along) {
            for (let slice = 0; slice <= 64; ++slice) {
                const d = slice / 64;
                const p = key.beanFacesLeft ? Qt.point(key.width*(1-d), key.height*along)
                    : Qt.point(key.width*along, key.height*d);
                if (key.containmentMask.contains(p)) return slice;
            }
            return 65;
        }
        function arcSpan(key, along) {
            let span = 0;
            for (let slice = 0; slice <= 64; ++slice) {
                const d = slice / 64;
                const p = key.beanFacesLeft ? Qt.point(key.width*(1-d), key.height*along)
                    : Qt.point(key.width*along, key.height*d);
                if (key.containmentMask.contains(p)) ++span;
            }
            return span;
        }
        if (!verify(!a.beanArcAroundNeighbor && !b.beanArcAroundNeighbor
                && x.beanArcAroundNeighbor && y.beanArcAroundNeighbor
                && arcInset(x,.86) >= arcInset(x,.14) + 2
                && arcInset(y,.14) >= arcInset(x,.86) + 4
                && arcSpan(y,.80) >= arcSpan(x,.20) + 3
                && arcInset(y,.93) > arcInset(y,.80)
                && Math.abs(arcInset(y,.50) - arcInset(x,.50)) <= 1
                && x.x + x.width < y.x,
                "Y keeps its upper curl and gains a full curved lower shoulder without moving either key")) return false;
        browserDeck.navigationZone=1;
        const socketY = named(y,"moldedBeanKeySocket"), capY=named(y,"moldedBeanKeyFace");
        const capMode=capY.containsMode;
        capY.containsMode=Shape.FillContains;
        fitInput.mousePress(y,y.width/2,y.height/2);
        if (!verify(y.pressed,"native hold Y")) return false;
        function horizontal(shape, row) {
            const hits=[];
            for (let i=0;i<=socketY.width*8;i++) {
                const px=i/8;
                if (shape.contains(socketY.mapToItem(shape,px,row))) hits.push(px);
            }
            return hits.length ? [hits[0],hits[hits.length-1]] : [];
        }
        let min=99, max=0, count=0, bias=0;
        for (let yy=socketY.height*.66; yy<socketY.height*.94; yy+=.25) {
            const outer=horizontal(socketY,yy), inner=horizontal(capY,yy);
            if (inner.length<2 || inner[1]-inner[0]<2 || outer.length<2) continue;
            const left=inner[0]-outer[0], right=outer[1]-inner[1];
            min=Math.min(min,left,right); max=Math.max(max,Math.abs(left-right-.5));
            bias += left-right;
            ++count;
        }
        function centerAt(fraction) {
            const interval=horizontal(capY,capY.y+capY.height*fraction);
            return (interval[0]+interval[1])/2;
        }
        if (!verify(centerAt(.50)-centerAt(.20) > y.width*.17
                && centerAt(.72)-centerAt(.91) > 1.10,
                "held Y leans left above center and folds left again below its bulb")) return false;
        console.info("HIFI_Y_HELD_FIT",browser.width,min,max,count,bias/count);
        if (!verify(count > 40 && min >= 1.875 && max <= .625
                && bias/count >= .4 && bias/count <= .7,
                "held Y keeps continuous recess clearance plus the intended inner half-pixel")) return false;
        fitInput.mouseMove(y,-10,-10);
        fitInput.mouseRelease(y,-10,-10);
        capY.containsMode=capMode;
        const old = [selects, loads, sources, browserDeck.browseIndex];
        browserDeck.navigationZone = 1;
        if (!verify(native.clickAt(a,1,1) && native.clickAt(x,x.width/2,x.height-1)
                && selects === old[0] && loads === old[1], "empty circle and bean corners do not click")) return false;
        if (!verify(browserDeck.navigationZone === 1 && native.activate(a,false) && selects === old[0]
                && loads === old[1]+1 && native.activate(x,true) && selects === old[0]+1
                && loads === old[1]+1, "A click loads, X keyboard selects without loading")) return false;
        if (!verify(native.activate(y,false) && browserDeck.navigationZone === 2
                && !a.available && native.activate(a,false) && loads === old[1]+1,
                "Y lights Now and A cannot load out of Results")) return false;
        if (!verify(native.activate(b,true) && browserDeck.navigationZone === 1
                && native.activate(b,false) && browserDeck.navigationZone === 0 && !b.available
                && native.activate(b,false) && browserDeck.navigationZone === 0
                && selects === old[0]+1 && loads === old[1]+1 && sources === old[2]
                && browserDeck.browseIndex === old[3], "Back is view-only and clamps at Source")) return false;
        if (!verify(native.activate(y,true) && browserDeck.navigationZone === 1
                && native.activate(y,false) && native.activate(y,false)
                && browserDeck.navigationZone === 0 && sources === old[2], "Y wraps all three views without changing source")) return false;
        browserDeck.transportMode = "mpris";
        if (!verify([a,b,x,y].every(k => !k.available)
                && native.activate(a,false) && native.activate(x,true)
                && selects === old[0]+1 && loads === old[1]+1, "all browser actions refuse Empress")) return false;
        browserDeck.transportMode = "mpd";
        if (!verify(native.activate(source,false) && sources === old[2]+1
                && browserDeck.catalogSource === "radio-browser", "source cycle remains its own deliberate button")) return false;
        browserDeck.nextBrowseCursor = "fixture-page";
        const pager = named(browser,"mediaDeckBrowserRadioPageKey");
        const oldPages = pages;
        const pagerTrackGap = pager.mapToItem(picker,0,0).x - picker.width;
        const bPagerGap = -b.mapToItem(pager,0,b.height).y;
        console.info("HIFI_PAGER_OPTICAL_CLEARANCE", browser.width, pagerTrackGap, bPagerGap);
        if (!verify(pager.visible && pager.available
                    && pager.mapToItem(diamond,0,0).x === x.x - 3
                    && pagerTrackGap >= 6 && pagerTrackGap <= 7 && bPagerGap >= 5
                    && pager.x + pager.width <= pager.parent.width
                    && pager.y + pager.height <= pager.parent.height
                    && pager.y === legend.y + legend.height + 3
                    && native.activate(pager,false) && pages === oldPages+1,
                    "station paging clears Track and B; only Radio requests one page")) return false;
        const refusesPaging = () => pager.visible && !pager.available
            && native.activate(pager,false) && pages === oldPages+1;
        fakeController.busy = true;
        if (!verify(refusesPaging(), "busy Radio cannot page")) return false;
        fakeController.busy = false;
        browserDeck.weatherBrowserVisible = true;
        if (!verify(refusesPaging(), "Weather refuses stale Radio cursor")) return false;
        browserDeck.weatherBrowserVisible = false;
        browserDeck.transportMode = "mpris";
        if (!verify(refusesPaging(), "Empress refuses stale Radio cursor")) return false;
        browserDeck.transportMode = "mpd";
        for (const kind of ["local-mpd","youtube","favorites"]) {
            browserDeck.catalogSource = kind;
            if (!verify(refusesPaging(), kind + " refuses stale Radio cursor")) return false;
        }
        browserDeck.catalogSource = "radio-browser";
        browserDeck.nextBrowseCursor = "";
        if (!verify(refusesPaging(), "Radio without next page stays visible but refuses input")) return false;
        browserDeck.catalogSource = "local-mpd";
        browserDeck.navigationZone = 1;
        return true;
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
                seek.insetPlastic = Object.assign({}, harness.finish, { shallowSliderBevel: true, deeperInnerCornerFacets: true, solidUnpowered: true, unpoweredGrayWash: 0.10 });
                gain.insetPlastic = seek.insetPlastic;
                gain.volumeActionPlastic = harness.finish;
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
                if (!verify(rails.every((rail, index) => rail && rail.depth === 2.5 && bevel.depth === 5
                                && !Qt.colorEqual(rail.seat, bevel.seat)
                                && Qt.colorEqual(rail.reflection, bevel.reflection)
                                && Qt.colorEqual(rail.ink, index === 0 ? Colors.magenta : index === 1 ? harness.finish.edge : Colors.cyan))
                            && !named(vs,"selectorInsetRailBevel"), "shallower slider cut; search and mixer keep their original depths")) return;
                const facings = [bevel].concat(rails).map(inset => named(inset, "plasticInsetOuterFacet"));
                if (!verify(facings.every(facet => facet && facet.visible && facet.x === -2 && facet.y === -2
                                && facet.width === facet.parent.width + 4
                                && facet.height === facet.parent.height + 4
                                && facet.notch === 2
                                && Qt.colorEqual(facet.highlight, Qt.alpha(Colors.shelfPlastic.highlight, 0.58)))
                            && !named(vs, "plasticInsetOuterFacet"), "two-pixel screen-plastic reflection outside each cut")) return;
                const diagonals = [bevel].concat(rails).map(inset => named(inset, "plasticInsetInnerCornerFacets"));
                if (!verify(diagonals.every((facet, index) => facet && facet.visible && facet.start === 1.5
                            && facet.baseEnd === (index === 0 ? 4.5 : 2.5)
                            && facet.end === facet.baseEnd + 1)
                            && !named(vs, "plasticInsetInnerCornerFacets"), "search and sliders get scaled inside cuts; mixer unchanged")) return;
                if (!verify(clearance(browser), "two pixels clear of both search-row keys") || !verifySearchArtwork()) return;
                const joystick = named(browser, "mediaDeckTuningJoystick");
                if (!verify(!named(browser, "mediaDeckNavigationDial")
                            && named(joystick, "selectorJoystickSocketBacking"),
                            "the new diamond leaves the fixed thumbstick paint alone")) return;
                const outline = named(joystick, "selectorJoystickExposedGrabOutline");
                const wash = named(joystick, "selectorJoystickGrabWash");
                if (!verify(bevel && bevel.width === bezel.width + 10 && bevel.height === bezel.height + 10
                            && outline && outline.visible && wash.visible && joystick.standardInteractionInk
                            && joystick.litAtRest && Qt.colorEqual(outline.border.color, Colors.cyan)
                            && Qt.colorEqual(wash.color, Qt.alpha(Colors.cyan, VisualLanguage.metalCapIdleWashOpacity)),
                            "outside bezel / idle cyan ring on available instrument")) return;
                joystick.dragging = true;
                if (!verify(outline.visible && wash.visible && Qt.colorEqual(outline.border.color, Colors.magenta)
                            && Qt.colorEqual(wash.color, Qt.alpha(Colors.magenta, VisualLanguage.metalCapActiveWashOpacity))
                            && outline.border.width === 1 && outline.width === wash.width,
                            "pressed magenta stroke follows center wash, not outer socket")) return;
                joystick.dragging = false;
                if (!verify(verifyWritingCaret(query) && bevel.lipWidth === 2,"search focus, typing and Return")) return;
                if (!verifyTrackHandle(picker, vs)) return;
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
                if (!verify(Qt.colorEqual(sth.color, Colors.joystickFaceGray)
                            && Qt.colorEqual(gs.handleColor, Colors.joystickFaceGray)
                            && sth.gradient && named(sth,"selectorHorizontalGripFacets").visible
                            && native.roundCapDepth(sth) && gh.gradient && !gh.gradient.powered
                            && named(gh,"selectorHorizontalGripFacets").opacity === 0.55,
                            "gray grip faces have directional depth even with dimmed inactive facets")
                        || !verifySeekPaint(ss, gs)) return;
                // The gradient QObject is non-bindable. Toggling an actual
                // grip owner must retire and restore its associated facets.
                ss.facetedJoystickGrip = false;
                if (!verify(!sth.gradient && !named(sth,"selectorHorizontalGripFacets").visible,
                            "no stale faceted finish when the real grip becomes flat")) return;
                ss.facetedJoystickGrip = true;
                if (!verify(sth.gradient && named(sth,"selectorHorizontalGripFacets").visible,
                            "same faceted finish restored on the real grip")) return;
                if (!verify(gs.unpoweredMoldedSlider && gh.opacity === 1 && gs.inactiveWash === 0.10
                            && Qt.colorEqual(gh.color, Qt.tint(gs.handleColor, Qt.rgba(0.5,0.5,0.5,0.10)))
                            && Qt.colorEqual(gs.trackPlastic.recess, Qt.tint(harness.finish.recess, Qt.rgba(0.5,0.5,0.5,0.10)))
                            && ss.inactiveWash === 0 && vs.inactiveWash === 0 && !vs.unpoweredMoldedSlider
                            && gainReadout.moldedKeyUnpowered && !gainReadout.available
                            && gainReadout.label === "HI-FI UNAVAILABLE"
                            && native.drag(gt,1,Math.round(gt.width)-1) && gain.gain === -1 && volumeRequests === 0,
                            "offline molded slider stays opaque and cannot write")) return;
                if (!verify(native.drag(st,1,Math.round(st.width)-1) && player.position===120,"seek x drag")) return;
                if (!verify(native.drag(st,Math.round(st.width)-1,1) && player.position===0,"seek x reverse")) return;
                native.right(ss);
                if (!verify(player.position===1,"seek right key")) return;
                gs.enabledSlider = true; // Test FX/input only; bound owner stays disabled.
                if (!verifySeekPaint(ss, gs)) return;
                if (!verify(gh.gradient.powered && named(gh,"selectorHorizontalGripFacets").opacity === 1,
                            "gain brightens the same cubular finish when available")) return;
                gs.valueRequested.connect(value=>{ harness.volumeRequests++; gs.currentValue=value; });
                if (!verify(native.drag(gt,1,Math.round(gt.width)-1) && gs.currentValue===100 && volumeRequests===1,"gain x drag")) return;
                if (!verify(native.drag(gt,Math.round(gt.width)-1,1) && gs.currentValue===0 && volumeRequests===2,"gain x reverse")) return;
                native.right(gs);
                if (!verify(gs.currentValue===1 && volumeRequests===3 && gain.epoch==="" && gain.gain===-1,"gain key/no owner writes")) return;
                if (!verifyFaceKeys()) return;
                seek.width = 250; gain.width = 300; browser.width = 304;
                browser.queryText = ""; query.focus = false;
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
                if (!verify(clearance(browser) && verifySearchArtwork() && verifyWritingCaret(query) && searches === 2,
                            "compact search still focuses, types and submits with two-pixel clearance")) return;
                if (!verifySeekPaint(ss, gs)) return;
                player.canSeek = false;
                const inactiveFill = named(ss, "selectorHorizontalProgressFill");
                if (!verify(ss.unpoweredMoldedSlider && inactiveFill && !inactiveFill.visible
                        && Qt.colorEqual(named(ss,"selectorHorizontalTick").color, harness.finish.edge)
                        && Qt.colorEqual(named(ss,"selectorInsetRailBevel").ink, harness.finish.edge)
                        && !named(ss, "selectorHorizontalGrooveGlow"),
                        "unavailable scrubber retains opaque gray paint with no glow")) return;
                if (!verifyTrackHandle(picker, vs) || !verifyFaceKeys()) return;
                console.info("HIFI_BROWSER_FACE_NATIVE_PASS", browser.width);
                console.info("HIFI_HORIZONTAL_NATIVE_PASS"); Qt.quit();
            }
        }
    }
}