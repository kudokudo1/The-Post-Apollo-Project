import QtQuick
import "../components"
import "MediaDeckPx6TrackDraft.js" as Track
import "MediaDeckPx6EqPreview.js" as Eq
import "MediaDeckPx6FxTwoDraft.js" as Insert

// Navigation and draft controls; actual FX and input mode only use
// explicit requests through their exact existing audio owners.
Item {
    id: menu
    objectName: "mediaDeckPx6SystemMenu"
    required property bool ready
    required property int rangeFloor
    required property int brightness
    signal rangeEdited(int value)
    signal brightnessEdited(int value)
    property string page: "home"
    property var tempoOwner: null
    readonly property bool tempoPage: page === "tempo"
    readonly property bool clockPage: page === "clock"
    property bool tempoFromSystem: false
    property int clockChoiceIndex: 0
    readonly property var clockChoices: ["INT","USB","BLE"]
    function openTempo(fromSystem) {
        if (!ready || !tempoOwner) return false;
        tempoFromSystem=fromSystem;
        rotationCarry=0;
        page="tempo";
        return true;
    }
    function openClock() {
        if (!ready || !tempoOwner) return false;
        clockChoiceIndex=0;
        rotationCarry=0;
        page="clock";
        return true;
    }
    function tempoFxKey(index) {
        if (!ready || !tempoPage || !tempoOwner) return false;
        if (index===0) tempoOwner.tapTempo();
        else if (index===1) tempoOwner.restartBeat();
        return index===0||index===1;
    }
    property bool fxAvailable: false
    property var fxOwner: null
    property bool fxReturnShift: false
    readonly property string fxOwnerEpoch: fxOwner?.epoch ?? ""
    readonly property bool fxLiveOwner: fxOwner?.available===true
    readonly property bool fxEffectEnabled: fxLiveOwner && fxOwner.enabled
    readonly property bool fxEffectActive: fxLiveOwner && fxOwner.active
    readonly property bool fxReturnPage: fxPage && fxReturnShift && !fxHeldChannel
    property int fxDraftReturn: 50
    readonly property int fxReturnPercent: fxLiveOwner ? Math.round(fxOwner.returnLevel*100) : fxDraftReturn
    readonly property string fxDisplayedPreset: fxLiveOwner ? fxOwner.preset : fxPresets[fxPresetIndex]
    readonly property int fxDisplayedPresetIndex: Math.max(0,fxPresets.indexOf(fxDisplayedPreset))
    readonly property bool fxPage: page === "fx-i"
    property bool fxDraftEnabled: false
    readonly property var fxPresets: ["DRONE","LIGHT","SMALL","MEDIUM","LARGE"]
    property int fxPresetIndex: 0
    property var fxDraftSends: ({})
    // Pointer click arms a send until another click; a physical hold remains
    // temporary, including the existing drag-over-selector gesture.
    property string fxArmedChannel: ""
    property string fxMomentaryChannel: ""
    readonly property string fxHeldChannel: fxMomentaryChannel || fxArmedChannel
    function clearFxTrack() {
        fxArmedChannel = "";
        fxMomentaryChannel = "";
        rotationCarry = 0;
    }
    function toggleFxTrack(channel) {
        if (!ready || !fxPage || !fxAvailable || !Track.valid(channel)) return;
        fxArmedChannel = fxArmedChannel === channel ? "" : channel;
        rotationCarry = 0;
    }
    readonly property var fxSendLevels: Track.channels.map(channel=>fxLiveOwner ? Math.round(fxOwner.sendLevel(channel)*100) : fxDraftSends[channel]??0)
    function openFxOne(shifted) {
        if (!ready || !fxAvailable) return;
        if (!shifted) {
            if(fxLiveOwner)fxOwner.request("enabled",!fxOwner.requestedValue("enabled","",fxOwner.enabled));
            else fxDraftEnabled = !fxDraftEnabled;
        }
        clearFxTrack();
        page = "fx-i";
    }
    function holdFxTrack(channel,down) {
        if (!down) {
            if (fxMomentaryChannel === channel) {
                fxMomentaryChannel = "";
                rotationCarry = 0;
            }
            return;
        }
        if (!ready || !fxPage || !fxAvailable || !Track.valid(channel) || fxMomentaryChannel) return;
        fxMomentaryChannel = channel;
        rotationCarry = 0;
    }
    onFxPageChanged: if (!fxPage) clearFxTrack()
    onFxLiveOwnerChanged: clearFxTrack()
    onFxOwnerEpochChanged: clearFxTrack()
    // FX II is one insert target, distinct from FX I's six send amounts.
    readonly property bool fxTwoPage: page === "fx-ii"
    property bool fxTwoDraftEnabled: false
    // Mouse latches this momentary preview; keyboard is press/release only.
    property bool fxFreezeLatched: false
    property bool fxFreezeKeyboardHeld: false
    readonly property bool fxFreezeMode: fxTwoMode === "freeze"
    readonly property string fxTwoBackendTarget: fxTwoTarget ? (fxOwner?.trackKeys?.[fxTwoTarget]??"") : "main"
    readonly property bool fxTwoLive: fxOwner?.insertAvailable===true
        && fxOwner.insertModes.includes(fxTwoMode) && fxOwner.insertTargets.includes(fxTwoBackendTarget)
    readonly property bool fxTwoMatch: fxTwoLive && fxOwner.insertState.mode===fxTwoMode
        && fxOwner.insertState.target===fxTwoBackendTarget
    readonly property bool fxTwoActualEnabled: fxTwoMatch && fxOwner.insertState.enabled
    readonly property bool fxTwoActualActive: fxTwoMatch && fxOwner.insertState.active
    readonly property bool fxTwoDisplayEnabled: fxTwoLive ? fxTwoActualEnabled : fxFreezeMode
        ? fxFreezeLatched || fxFreezeKeyboardHeld : fxTwoDraftEnabled
    readonly property bool fxTwoTransition: fxOwner?.insertAvailable===true && fxOwner.insertState.enabled && !fxTwoMatch
    function fxTwoIntent(){return fxOwner?.insertAvailable ? fxOwner.requestedValue("insert","",fxOwner.insertState):null;}
    function fxTwoApply(settings,enabled){
        if(!fxTwoLive)return false;
        return fxOwner.request("insert",{target:fxTwoBackendTarget,mode:fxTwoMode,settings,enabled});
    }
    function fxTwoSelectOwner(){
        const intent=fxTwoIntent();
        if(!intent?.enabled)return;
        fxTwoMode=intent.mode;
        fxTwoTarget=Object.keys(fxOwner.trackKeys).find(key=>fxOwner.trackKeys[key]===intent.target)??"";
    }
    function clearFxFreeze() {
        fxFreezeLatched = false;
        fxFreezeKeyboardHeld = false;
    }
    function setFxFreezeKeyboard(down) {
        if (!down) { fxFreezeKeyboardHeld=false; return; }
        if (!ready || !fxAvailable || !fxFreezeMode) return;
        // A deliberate keyboard hold takes over the mouse latch; release
        // always returns Freeze to its inactive preview state.
        fxFreezeLatched=false;
        fxFreezeKeyboardHeld=true;
        page="fx-ii";
        rotationCarry=0;
    }
    onFxTwoPageChanged: if (!fxTwoPage) clearFxFreeze()
    onFxFreezeModeChanged: if (!fxFreezeMode) clearFxFreeze()
    property string fxTwoMode: Insert.effects[0]
    property string fxTwoTarget: ""
    property string fxTwoFilterParameter: "cutoff"
    property var fxTwoDrafts: ({})
    readonly property var fxTwoSelection: Insert.describe(fxTwoLive?fxOwner.insertState.settings:fxTwoDrafts,fxTwoMode,fxTwoFilterParameter)
    function openFxTwo(shifted) {
        if (!ready || !fxAvailable) return;
        if(!fxTwoPage && fxOwner?.insertAvailable)fxTwoSelectOwner();
        const prior=fxTwoIntent();
        if (shifted && fxTwoPage) {
            fxTwoMode = Insert.next(fxTwoMode);
            fxTwoFilterParameter = "cutoff";
            if(prior){
                if(fxTwoLive)fxTwoApply(prior.settings,prior.enabled);
                else if(prior.enabled)fxOwner.bypassInsert();
            }
        } else if (!shifted) {
            if(fxTwoLive)fxTwoApply(prior.settings,!prior.enabled);
            else if (fxFreezeMode) {
                if (!fxFreezeKeyboardHeld) fxFreezeLatched = !fxFreezeLatched;
            } else fxTwoDraftEnabled = !fxTwoDraftEnabled;
        }
        rotationCarry=0;
        page="fx-ii";
    }
    function pickFxTwoTarget(channel) {
        if (!ready || !fxAvailable || !fxTwoPage || !Track.valid(channel))return;
        const prior=fxTwoIntent();
        fxTwoTarget = fxTwoTarget === channel ? "" : channel;
        if(prior && fxTwoLive)fxTwoApply(prior.settings,prior.enabled);
        rotationCarry = 0;
    }
    onFxAvailableChanged: if (!fxAvailable && (fxPage || fxTwoPage)) reset()
    property var masterOwner: null
    readonly property bool masterAvailable: masterOwner?.masterAvailable === true
    readonly property real masterVolume: masterAvailable ? masterOwner.masterVolume : -1
    property bool masterReadoutActive: false
    property string masterGestureTicket: ""
    function beginRingGesture() {
        if (page !== "home") return;
        rotationCarry = 0;
        masterGestureTicket = masterAvailable ? masterOwner.masterTicket : "";
    }
    function endRingGesture() {
        masterGestureTicket = "";
    }
    function turnMaster(turns) {
        masterReadoutActive = true;
        masterTimeout.restart();
        if (!masterAvailable || !masterGestureTicket
                || masterGestureTicket !== masterOwner.masterTicket
                || !Number.isFinite(masterVolume) || masterVolume < 0 || masterVolume > 1)
            return;
        const next = Math.max(0,Math.min(1,Math.round((masterVolume+turns*.02)*100)/100));
        if (next !== masterVolume) masterOwner.requestMasterVolume(next,masterGestureTicket);
    }
    onPageChanged: if (page !== "home") {
        masterReadoutActive = false;
        masterGestureTicket = "";
        masterTimeout.stop();
    }
    Timer {
        id: masterTimeout
        interval: 2300
        onTriggered: menu.masterReadoutActive = false
    }
    property var routes: null
    property string routeFamily: page.startsWith("cue") ? "cue"
        : page.startsWith("aux") ? "aux" : ""
    property int routeIndex: 0
    property int auxChannel: 0
    property int routeValue: 0
    // Track conditioning is separate from FX, fader and routes; compressor remains dry.
    property var trackPresets: ({})
    property var eqPresets: ({})
    property string trackChannel: ""
    property string trackMode: ""
    property string trackEqBand: "high"
    readonly property bool trackPage: page === "track" && Track.valid(trackChannel)
    readonly property bool trackLive: !!fxOwner?.trackReadback(trackChannel) && ["filter","gain","pan","eq"].includes(trackMode)
    readonly property var trackSelection: Track.describe(trackLive?{[trackChannel]:fxOwner.trackReadback(trackChannel)}:trackPresets,trackChannel,trackMode)
    readonly property var trackEqSelection: Eq.describe(Track.channels,eqPresets,trackChannel+"/"+trackEqBand)
    function trackInspect(channel) {
        if (!ready || !Track.valid(channel)) return;
        trackMode = trackPage && trackChannel === channel ? Track.nextPage(trackMode) : Track.pages[0];
        trackChannel = channel;
        trackEqBand = "high";
        rotationCarry = 0;
        page = "track";
    }
    function inspectTrackEqBand(channel,band) {
        if (!trackPage || trackMode !== "eq" || !Track.valid(channel) || !Eq.bands.includes(band)) return;
        trackChannel = channel;
        trackEqBand = band;
    }
    property int systemIndex: 0
    property int meterIndex: 0
    // One real physical Patch In; the six built-in strips are not jacks.
    property string inputSeat: ""
    property string inputRequestedMode: "stereo"
    property string inputActiveMode: ""
    property var inputSupportedModes: ["stereo"]
    property bool inputMonoRequested: false
    signal inputFormatRequested(string mode)
    property bool inputBalanceAvailable: false
    property var inputBalance: null
    property var inputBalanceIntent: null
    signal inputBalanceRequested(real value)
    readonly property bool inputBalancePage: page==="input-balance"
    readonly property string inputBalanceStatus: inputBalanceAvailable ? "LINKED"
        : inputActiveMode ? inputActiveMode.toUpperCase()+" LIVE" : "NO LINK"
    property int inputIndex: 1
    readonly property var inputModes: ["MONO", "STEREO", "SPLIT"]
    readonly property string inputChoice: inputModes[inputIndex].toLowerCase()
    readonly property bool inputChoiceSupported: inputSupportedModes.includes(inputChoice)
    readonly property string inputStatus: !inputChoiceSupported ? "NOT WIRED"
        : inputMonoRequested ? "MONO BLOCKED"
        : inputActiveMode === inputChoice ? "LINKED" : inputActiveMode ? inputActiveMode.toUpperCase()+" LIVE" : "NO LINK"
    onInputSeatChanged: {
        if (ready && inputSeat) openInputMode();
    }
    function openInputMode() {
        if (!ready) return;
        inputIndex = Math.max(0, inputModes.indexOf(inputRequestedMode.toUpperCase()));
        rotationCarry = 0;
        page = "input-mode";
    }
    property int draftIndex: 0
    property real rotationCarry: 0
    readonly property var floors: [-54, -42, -30, -24]
    readonly property var levels: [35, 65, 100]
    readonly property var meterRows: ["RANGE", "BRIGHT", "SOURCE"]
    visible: ready && (page !== "home" || masterReadoutActive)
    z: 3
    clip: true

    onReadyChanged: if (!ready) reset()
    readonly property var routeRows: {
        if (!routes) return [];
        switch (page) {
        case "cue": return ["SOURCE", "LEVEL", "OUT", routes.cueMonitor?.status ?? routes.outputStatus];
        case "aux": return ["SEND", "LEVEL", "PRE/POST", "OUT", routes.outputStatus];
        case "cue-source": return ["MAIN", "TRACKS"];
        case "cue-tracks": return routes.labels.map((label, i) =>
            (routes.cueTracks.includes(routes.ids[i]) ? "+ " : "  ") + label);
        case "aux-sends": return routes.labels;
        case "aux-tap": return ["PRE", "POST"];
        case "cue-out": {
            const monitor = routes.cueMonitor;
            if (!monitor?.choices.length) return ["NO OUTPUT", monitor?.status ?? routes.outputStatus];
            return monitor.choices.map(device => (device.serial === monitor.selected ? "+ " : "") + device.name);
        }
        case "aux-out": return ["NO OUTPUT", routes.outputStatus];
        case "cue-level": case "aux-level": case "aux-send":
            return [routeValue + "%", "PUSH SAVE"];
        default: return [];
        }
    }
    readonly property bool routeRoot: page === "cue" || page === "aux"
    readonly property bool routeEditable: page === "cue-level" || page === "aux-level" || page === "aux-send"
    readonly property bool routeStatic: page === "aux-out" || (page === "cue-out" && !routes?.cueMonitor?.choices.length)
    readonly property int routeSelectable: routeStatic ? 0
        : routeEditable ? 1
        : routeRows.length - (routeRoot ? 1 : 0)
    readonly property int routeOffset: routeRoot
        ? Math.max(0, Math.min(routeIndex - 1, routeSelectable - 3))
        : Math.max(0, Math.min(routeIndex - 2, routeRows.length - 4))
    readonly property var visibleRouteRows: routeRoot
        ? routeRows.slice(routeOffset, routeOffset + 3).concat([routeFamily === "cue" ? routes.cueMonitor?.status ?? routes.outputStatus : routes.outputStatus])
        : routeRows.slice(routeOffset, routeOffset + 4)
    readonly property string routeTitle: ({
        "cue": "CUE", "cue-source": "CUE SRC", "cue-tracks": "CUE TRACK",
        "cue-level": "CUE LEVEL", "cue-out": "CUE OUT",
        "aux": "AUX", "aux-sends": "AUX SEND", "aux-level": "AUX LEVEL",
        "aux-tap": "AUX TAP", "aux-out": "AUX OUT",
        "aux-send": "SEND " + (routes?.labels[auxChannel] ?? "")
    })[page] ?? ""
    function enterRoute(target, index = 0) {
        page = target;
        routeIndex = index;
        rotationCarry = 0;
    }
    function toggleRoute(which) {
        if (!ready || !routes || (which !== "cue" && which !== "aux")) return;
        enterRoute(routeFamily === which ? "home" : which);
    }
    function backRoute() {
        if (page === "cue" || page === "aux") enterRoute("home");
        else if (page === "cue-tracks") enterRoute("cue-source", 1);
        else if (page === "cue-source") enterRoute("cue", 0);
        else if (page === "cue-level") enterRoute("cue", 1);
        else if (page === "cue-out") enterRoute("cue", 2);
        else if (page === "aux-send") enterRoute("aux-sends", auxChannel);
        else if (page === "aux-sends") enterRoute("aux", 0);
        else if (page === "aux-level") enterRoute("aux", 1);
        else if (page === "aux-tap") enterRoute("aux", 2);
        else if (page === "aux-out") enterRoute("aux", 3);
    }
    function selectRoute() {
        if (page === "cue") {
            if (routeIndex === 0) enterRoute("cue-source", routes.cueKind === "tracks" ? 1 : 0);
            else if (routeIndex === 1) {
                routeValue = routes.cueLevel;
                enterRoute("cue-level");
            } else enterRoute("cue-out");
        } else if (page === "cue-source") {
            routes.setCueKind(routeIndex === 0 ? "main" : "tracks");
            if (routeIndex === 0) enterRoute("cue", 0);
            else enterRoute("cue-tracks");
        } else if (page === "cue-tracks") routes.toggleCueTrack(routes.ids[routeIndex]);
        else if (page === "aux") {
            if (routeIndex === 0) enterRoute("aux-sends");
            else if (routeIndex === 1) {
                routeValue = routes.auxLevel;
                enterRoute("aux-level");
            } else if (routeIndex === 2) enterRoute("aux-tap", routes.auxTap === "pre" ? 0 : 1);
            else enterRoute("aux-out");
        } else if (page === "aux-sends") {
            auxChannel = routeIndex;
            routeValue = routes.sendPercent(routes.ids[auxChannel]);
            enterRoute("aux-send");
        } else if (page === "aux-tap") {
            routes.setAuxTap(routeIndex === 0 ? "pre" : "post");
            backRoute();
        } else if (routeEditable) {
            if (page === "aux-send") routes.setAuxSend(routes.ids[auxChannel], routeValue);
            else routes.setRouteLevel(routeFamily, routeValue);
            backRoute();
        } else if (page === "cue-out" && !routeStatic) routes.cueMonitor.pick(routeIndex);
        else if (routeStatic) backRoute();
    }
    function reset() {
        page = "home";
        masterReadoutActive = false;
        masterGestureTicket = "";
        masterTimeout.stop();
        systemIndex = 0;
        meterIndex = 0;
        draftIndex = 0;
        routeIndex = 0;
        rotationCarry = 0;
    }
    function openSystem() {
        if (!ready) return;
        systemIndex = 0;
        meterIndex = 0;
        rotationCarry = 0;
        page = "system";
    }
    function back() {
        if (!ready) return;
        if (page === "home") {
            masterReadoutActive = false;
            masterTimeout.stop();
            return;
        }
        rotationCarry = 0;
        if (tempoPage || clockPage) {
            page = clockPage || tempoFromSystem ? "system" : "home";
            return;
        }
        if (routeFamily) { backRoute(); return; }
        page = page === "range" || page === "brightness" || page === "source" ? "meter"
            : page === "input-balance" ? "input-mode"
            : page === "meter" || page === "input-mode" ? "system" : "home";
    }
    function select() {
        if (!ready) return false;
        if (page === "home") {
            masterReadoutActive = false;
            masterTimeout.stop();
            return openTempo(false);
        }
        if (tempoPage) {
            if (tempoOwner) tempoOwner.toggle();
            rotationCarry=0;
            return true;
        }
        if (clockPage) {
            // INT is the only real owner. USB/BLE and MIDI OUT are not
            // attached, so a selector press cannot invent clock admission.
            return true;
        }
        rotationCarry = 0;
        if (routeFamily) { selectRoute(); return true; }
        if (fxTwoPage) {
            if (fxTwoMode === "filter")
                fxTwoFilterParameter = fxTwoFilterParameter === "cutoff" ? "resonance" : "cutoff";
            else if (fxFreezeMode) fxTwoDrafts = Insert.resetFreeze(fxTwoDrafts);
            return true;
        }
        if (fxPage) return true;
        if (trackPage) {
            if (trackMode === "eq") {
                const order = ["high","mid","low"];
                trackEqBand = order[(order.indexOf(trackEqBand)+1)%order.length];
            }
            return true;
        }
        if (page === "system") {
            if (systemIndex === 1) openInputMode();
            else if (systemIndex === 2) openTempo(true);
            else if (systemIndex === 3) openClock();
            else page = "meter";
            return true;
        }
        if (page === "input-mode") {
            // Each available format is requested through the exact patch owner.
            if (inputChoiceSupported && !inputMonoRequested) {
                inputFormatRequested(inputChoice);
                if(inputChoice==="split")page="input-balance";
                else back();
            }
            return true;
        }
        if(inputBalancePage){back();return true;}
        if (page === "meter") {
            page = ["range", "brightness", "source"][meterIndex];
            if (page === "range") draftIndex = Math.max(0, floors.indexOf(rangeFloor));
            if (page === "brightness") draftIndex = Math.max(0, levels.indexOf(brightness));
            return true;
        }
        if (page === "range") rangeEdited(floors[draftIndex]);
        if (page === "brightness") brightnessEdited(levels[draftIndex]);
        page = "meter";
        return true;
    }
    function ringTurn(delta) {
        if (!ready) return;
        // Accumulate the existing annular pointer rotation; a small click
        // wobble does not move a row or accidentally apply a setting.
        const step = 22;
        rotationCarry += delta;
        const turns = Math.trunc(rotationCarry / step);
        if (!turns) return;
        rotationCarry -= turns * step;
        if (page === "home") { turnMaster(turns); return; }
        function wrap(value, length) { return ((value % length) + length) % length; }
        if (tempoPage) { if(tempoOwner)tempoOwner.setBpm(tempoOwner.bpm+turns); return; }
        if (clockPage) { clockChoiceIndex=wrap(clockChoiceIndex+turns,clockChoices.length); return; }
        if (fxTwoPage) {
            const prior=fxTwoIntent();
            if(fxTwoLive && prior){
                const next=Insert.edit(prior.settings,fxTwoMode,fxTwoFilterParameter,turns);
                if(next!==prior.settings)fxTwoApply(next,prior.enabled);
            }else fxTwoDrafts = Insert.edit(fxTwoDrafts,fxTwoMode,fxTwoFilterParameter,turns);
            return;
        }
        if (fxPage) {
            if (fxHeldChannel) {
                if(fxLiveOwner){
                    const base=fxOwner.requestedValue("send",fxHeldChannel,fxOwner.sendLevel(fxHeldChannel));
                    fxOwner.request("send",Math.max(0,Math.min(1,base+turns*.02)),fxHeldChannel);
                }else{
                    const value=Math.max(0,Math.min(100,(fxDraftSends[fxHeldChannel]??0)+turns*2));
                    fxDraftSends=Object.assign({},fxDraftSends,{[fxHeldChannel]:value});
                }
            }else if(fxReturnShift){
                if(fxLiveOwner){
                    const base=fxOwner.requestedValue("return","",fxOwner.returnLevel);
                    fxOwner.request("return",Math.max(0,Math.min(1,base+turns*.02)));
                }else fxDraftReturn=Math.max(0,Math.min(100,fxDraftReturn+turns*2));
            }else if(fxLiveOwner){
                const current=fxOwner.requestedValue("preset","",fxOwner.preset);
                fxOwner.request("preset",fxPresets[wrap(Math.max(0,fxPresets.indexOf(current))+turns,fxPresets.length)]);
            }else fxPresetIndex=wrap(fxPresetIndex+turns,fxPresets.length);
            return;
        }
        if (trackPage) {
            if (trackMode !== "eq"){
                if(trackLive){
                    const prior=fxOwner.trackIntent(trackChannel);
                    if(prior){
                        const before={[trackChannel]:prior},next=Track.edit(before,trackChannel,trackMode,turns);
                        if(next!==before)fxOwner.requestTrackParameter(trackChannel,trackMode,next[trackChannel][trackMode]);
                    }
                }else trackPresets = Track.edit(trackPresets,trackChannel,trackMode,turns);
            }
            return;
        }
        if (routeEditable) routeValue = Math.max(0, Math.min(100, routeValue + turns * 10));
        else if (routeFamily && routeSelectable > 0) routeIndex = wrap(routeIndex + turns, routeSelectable);
        if (page === "system") systemIndex = wrap(systemIndex + turns, tempoOwner ? 4 : 2);
        if (page === "input-mode") inputIndex = wrap(inputIndex + turns, inputModes.length);
        if(inputBalancePage && inputBalanceAvailable && Number.isFinite(inputBalanceIntent))
            inputBalanceRequested(Math.max(-1,Math.min(1,inputBalanceIntent+turns*.02)));
        if (page === "meter") meterIndex = wrap(meterIndex + turns, meterRows.length);
        if (page === "range") draftIndex = wrap(draftIndex + turns, floors.length);
        if (page === "brightness") draftIndex = wrap(draftIndex + turns, levels.length);
    }

    Rectangle { anchors.fill: parent; color: "#160d20" }
    GohuText {
        objectName: "mediaDeckPx6SystemMenuTitle"
        visible: !menu.trackPage && !menu.fxPage && !menu.fxTwoPage && !menu.masterReadoutActive && !menu.tempoPage && !menu.clockPage
        x: 1
        y: 0
        width: parent.width - 2
        text: menu.routeFamily ? menu.routeTitle : menu.page === "system" ? "SYSTEM" : menu.page === "meter" ? "METER"
            : menu.page === "input-mode" ? "IN MODE" : menu.inputBalancePage ? "BALANCE" : menu.page === "range" ? "RANGE" : menu.page === "brightness" ? "BRIGHT" : "SOURCE"
        color: Colors.cyan
        font.pixelSize: menu.width < 42 ? 7 : 8
        elide: Text.ElideRight
    }
    Repeater {
        model: menu.routeFamily ? menu.visibleRouteRows
            : menu.page === "system" ? (menu.tempoOwner?["METER", "INPUT MODE", "TEMPO", "CLOCK"]:["METER", "INPUT MODE"])
            : menu.page === "meter" ? menu.meterRows
            : menu.page === "range" ? [menu.floors[menu.draftIndex] + " dB", "PUSH SAVE"]
            : menu.page === "brightness" ? [menu.levels[menu.draftIndex] + "%", "PUSH SAVE"]
            : menu.page === "source" ? ["AUTO", "FIXED TAP", "NO PRE/POST"] : []
        Item {
            id: row
            required property string modelData
            required property int index
            readonly property bool routeStatusRow: menu.routeRoot && index === 3
            readonly property bool chosen: (menu.routeFamily && !routeStatusRow && menu.routeSelectable > 0
                && index + menu.routeOffset === menu.routeIndex)
                || (menu.page === "system" && index === menu.systemIndex)
                || (menu.page === "meter" && index === menu.meterIndex)
                || ((menu.page === "range" || menu.page === "brightness") && index === 0)
            x: 0
            y: 11 + index * height
            width: menu.width
            height: Math.max(8, Math.min(12, Math.floor((menu.height - 13) / 4)))
            Rectangle {
                anchors.fill: parent
                visible: row.chosen
                color: "#3a2948"
                radius: 1
            }
            GohuText {
                x: 1
                width: parent.width - 2
                anchors.verticalCenter: parent.verticalCenter
                text: row.modelData
                color: row.chosen ? Colors.yellow : "#b5a1be"
                font.pixelSize: menu.width < 42 ? 6 : 7
                elide: Text.ElideRight
            }
        }
    }
    MediaDeckTempoReadout {
        anchors.fill: parent
        visible: menu.tempoPage
        tempoOwner: menu.tempoOwner
    }
    MediaDeckTempoClockReadout {
        anchors.fill: parent
        visible: menu.clockPage
        choice: menu.clockChoices[menu.clockChoiceIndex]
        source: menu.tempoOwner?.clockSource ?? "INT"
        midiOutAvailable: menu.tempoOwner?.midiOutAvailable === true
    }
    MediaDeckPx6FxTwoReadout {
        anchors.fill: parent
        visible: menu.fxTwoPage
        dryEnabled: menu.fxTwoDisplayEnabled
        liveAvailable: menu.fxTwoLive
        actualEnabled: menu.fxTwoActualEnabled
        actualActive: menu.fxTwoActualActive
        switching: menu.fxTwoTransition
        selection: menu.fxTwoSelection
        targetTrack: menu.fxTwoTarget==="patch"?-2:Track.channels.indexOf(menu.fxTwoTarget)
    }
    MediaDeckPx6FxOneReadout {
        anchors.fill: parent
        visible: menu.fxPage
        dryEnabled: menu.fxDraftEnabled
        liveAvailable: menu.fxLiveOwner
        effectEnabled: menu.fxEffectEnabled
        effectActive: menu.fxEffectActive
        presetIndex: menu.fxDisplayedPresetIndex
        preset: menu.fxDisplayedPreset
        showReturn: menu.fxReturnPage
        returnPercent: menu.fxReturnPercent
        heldTrack: Track.channels.indexOf(menu.fxHeldChannel)
        sends: menu.fxSendLevels
    }
    Loader {
        anchors.fill: parent
        active: menu.trackPage
        sourceComponent: menu.trackMode === "eq" ? trackEqComponent : trackOtherComponent
    }
    Component {
        id: trackEqComponent
        MediaDeckPx6EqReadout { selection: menu.trackEqSelection; live:menu.trackLive }
    }
    Component {
        id: trackOtherComponent
        MediaDeckPx6TrackReadout { selection: menu.trackSelection; live:menu.trackLive }
    }
    MediaDeckPx6MasterReadout {
        anchors.fill: parent
        visible: menu.page === "home" && menu.masterReadoutActive
        volume: menu.masterVolume
        available: menu.masterAvailable
    }
    MediaDeckPx6InputReadout {
        anchors.fill: parent
        anchors.topMargin: 10
        visible: menu.page === "input-mode" || menu.inputBalancePage
        balanceMode: menu.inputBalancePage
        balance: menu.inputBalanceAvailable?menu.inputBalance:null
        selection: menu.inputIndex
        mode: menu.inputModes[menu.inputIndex]
        status: menu.inputBalancePage?menu.inputBalanceStatus:menu.inputStatus
    }
    MouseArea {
        objectName: "mediaDeckPx6ScreenBack"
        anchors.fill: parent
        enabled: menu.visible
        acceptedButtons: Qt.RightButton
        onClicked: menu.back()
        Accessible.role: Accessible.Pane
        Accessible.name: "PX-6 " + menu.page + " menu"
        Accessible.description: "Right-click to go back one level. Turn Select to navigate, press it to choose."
    }
}
