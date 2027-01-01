import QtQuick
import QtMultimedia
import Quickshell
import Quickshell.Io
import "../components"
import "../components/Px7MiniDisc.js" as Disc
import "../components/MediaDeckCartridgeGestures.js" as Cartridge

Item {
    id: reader
    property bool workingMode:true
    // This mouth is also the physical round-disc exit. An empty cartridge
    // reader yields its existing right-click to the exact stack owner.
    property var externalMouthReceipt:null
    property var ejectExternalMouth:null
    property var glassStockGrip:null
    property var glassStockAt:null
    property var glassStockEject:null
    readonly property var glassStockSurface: glassStockOwner

    property var workOnOutput:null
    required property var output
    required property bool ready
    required property bool mechanismClear
    required property bool transportIdle
    required property real pixelsPerMm
    required property rect portOnOutput
    required property rect opticalPortOnOutput
    required property bool opticalIntakeReady
    required property var confirmOpticalSource
    readonly property bool opticalPayloadPending: pending?.op==="optical"
    property var opticalPreviewOwner: null
    readonly property bool opticalPreview: !!opticalPreviewOwner
    readonly property var looseSurfaces: [portable,dataPortable]
    readonly property var mountedMouthSurface: mouthOwner
    readonly property bool hasDataPlay: Disc.isDataPlay(loaded)
    readonly property string mediaBrand: hasDataPlay || Disc.isBlankDataPlay(loaded) ? "DATAPLAY" : "MINIDISC"
    required property var playbackDevice
    required property int gainPercent
    required property bool muted
    required property var captureOwner
    readonly property bool hasCart: !!loaded
    readonly property var blank: Disc.isBlank(loaded) ? loaded : null
    readonly property var dataPlayBlank: Disc.isBlankDataPlay(loaded) ? loaded : null
    readonly property var recordableBlank: blank ?? dataPlayBlank
    readonly property bool dataPlayEncoderAvailable: !!dataPlayBlank && captureOwner?.probedDataPlayBlank === dataPlayBlank
    readonly property bool recording: !!recordableBlank && (dataPlayBlank
        ? captureOwner?.capturedDataPlayBlank === dataPlayBlank : captureOwner?.capturedMiniDiscBlank === blank)
        && captureOwner.busy
    property var recordedDataPlayCart: null
    onDataPlayEncoderAvailableChanged: if (dataPlayBlank && !recording && !pending)
        status=dataPlayEncoderAvailable ? "BLANK DATAPLAY / AAC READY" : "AAC ENCODER UNAVAILABLE"
    readonly property bool encoderAvailable: captureOwner?.miniDiscEncodingAvailable === true
    readonly property bool playing: player.playbackState === MediaPlayer.PlayingState
    readonly property bool paused: player.playbackState === MediaPlayer.PausedState
    readonly property bool occupied: !!loaded || !!portable.token || !!dataPortable.token || !!pending
    readonly property real depthVisible: loaded ? Math.min(16,loaded.height*.24) : 0
    readonly property bool outputReady: !!String(playbackDevice?.id || "")
    property var loaded: null
    property var pending: null
    property string status: ""
    property string playbackUri: ""
    // Picker and proof callbacks carry both the exact cartridge and original output.
    function command(op, cart, source=null) {
        if (pending || (op==="optical" ? !opticalIntakeReady : !ready || !mechanismClear))
            return false;
        pending = { op, cart, output, pixelsPerMm, blank:reader.recordableBlank, source };
        probe.haveReply = probe.exited = false;
        probe.reply = "";
        const argv = ["/usr/bin/python3","-B",Quickshell.shellPath("scripts/media/hifi_minidisc_source.py")];
        if(op==="choose"){
            const request=pending;
            const admitted=CredenzaFilePicker.request(reader,{mode:"file",title:"SELECT LOCAL PX-7 CARTRIDGE AUDIO",extensions:["aea","aac","m4a"]},
                urls=>{
                    if(pending!==request)return;
                    if(output!==request.output||pixelsPerMm!==request.pixelsPerMm||!ready||!mechanismClear||!workingMode){
                        pending=null;return;
                    }
                    probe.exec(argv.concat(["--inspect-uri",urls[0]]));
                },()=>{if(pending===request)pending=null;});
            if(!admitted){pending=null;status="FILE PICKER UNAVAILABLE";}
            return admitted;
        }
        argv.push("--verify",cart.path,cart.identity);
        probe.exec(argv);
        return true;
    }
    function cancelFileChoice(){
        if(CredenzaFilePicker.owns(reader)){CredenzaFilePicker.cancel(reader,false);if(pending?.op==="choose")pending=null;}
    }
    onOutputChanged:cancelFileChoice()
    onPixelsPerMmChanged:cancelFileChoice()
    onWorkingModeChanged:if(!workingMode)cancelFileChoice()
    Component.onDestruction:cancelFileChoice()
    function mouthClick() {
        if (loaded) return eject();
        return !portable.token && command("choose",null);
    }
    function issueBlank() {
        if (!ready || !mechanismClear || loaded || pending || portable.token || looseGrabActive()) return false;
        const token=Disc.blank(pixelsPerMm);
        const place=separateParkPoint(token,exitPoint(token),portable);
        if (!place || !portable.park(token,place)) return false;
        status=encoderAvailable ? "SLIDE BLANK UP TO LOAD" : "ATRAC1 ENCODER UNAVAILABLE";
        return true;
    }
    property bool formatBlocked: false
    readonly property string blankDataPlayStockState: Disc.isBlankDataPlay(loaded) ? "seated"
        : Disc.isBlankDataPlay(dataPortable.token) ? "out" : recordedDataPlayCart ? "filled" : "stock"
    readonly property bool canUseDataPlayStock: ready && mechanismClear && transportIdle && !pending
        && !loaded && !looseGrabActive() && (blankDataPlayStockState === "out" || blankDataPlayStockState === "stock" && !dataPortable.token)
    function useDataPlayStock() {
        if (!canUseDataPlayStock) return false;
        if (blankDataPlayStockState === "out") {
            const exact=dataPortable.token;
            if (!Disc.isBlankDataPlay(exact) || dataPortable.parkedOutput!==output || !dataPortable.retire(exact)) return false;
            status="";
            return true;
        }
        const token=Disc.blankDataPlay(pixelsPerMm);
        const place=separateParkPoint(token,exitPoint(token),dataPortable);
        if (!place || !dataPortable.park(token,place)) return false;
        status="SLIDE BLANK DATAPLAY UP / NO AUDIO";
        return true;
    }
    function dataPlayKind(cart) { return Disc.isDataPlay(cart) || Disc.isBlankDataPlay(cart); }
    function looseFor(cart) { return dataPlayKind(cart) ? dataPortable : portable; }
    function stockSurface(key) { return key==="stock:blank-dataplay" ? dataPortable : portable; }
    function looseGrabActive() { return portable.portableGrabActive || dataPortable.portableGrabActive; }
    function separateParkPoint(cart, preferred, target) {
        if (!cart || !preferred || !output) return null;
        const other=target===portable ? dataPortable : portable;
        if (!other.token || other.parkedOutput!==output) return preferred;
        const here=other.departureProgress<1 ? other.departureTo : other.position;
        const right=here.x+other.token.width, bottom=here.y+other.token.height;
        const clear=p=>p.x>=right+6 || p.x+cart.width<=here.x-6
            || p.y>=bottom+6 || p.y+cart.height<=here.y-6;
        const clamp=p=>Qt.point(Math.max(0,Math.min(output.width-cart.width,p.x)),
            Math.max(0,Math.min(output.height-cart.height,p.y)));
        const attempts=[preferred,Qt.point(preferred.x,bottom+8),Qt.point(right+8,preferred.y),
            Qt.point(here.x-cart.width-8,preferred.y),Qt.point(preferred.x,here.y-cart.height-8)];
        return attempts.map(clamp).find(clear) ?? null;
    }
    function glassStockAvailable(key) {
        if (key === "stock:blank-dataplay") return blankDataPlayStockState === "stock";
        if (key === "stock:blank-minidisc") return !Disc.isBlank(loaded) && !Disc.isBlank(portable.token);
        return false;
    }
    function canSetOutGlassStock(key) {
        // Unloading visible stock isn't a feed, a capture or a playback
        // command. The loose layer alone must be free, and a loaded
        // cartridge must remain accessible to the original slot holder.
        return glassStockAvailable(key) && !!output && !loaded && !stockSurface(key).token
            && !looseGrabActive();
    }
    function setOutGlassStock(key, visibleExit) {
        if (!canSetOutGlassStock(key)) return false;
        const mini=key==="stock:blank-minidisc";
        const token=mini ? Disc.blank(pixelsPerMm) : Disc.blankDataPlay(pixelsPerMm);
        const mouth=portOnOutput;
        const target=looseFor(token);
        const normal=ready && mechanismClear && !pending ? separateParkPoint(token,exitPoint(token),target) : null;
        if (normal && normal.y>=mouth.y+4) {
            const origin=Qt.point(mouth.x+(mouth.width-token.width)/2,mouth.y-token.height);
            if (!target.park(token,normal,origin,-1,0,mouth.y)) return false;
        } else {
            // The mouth may be covered or offscreen. Present the exact
            // blank beside the visible module without interfering with it.
            const anchor=visibleExit;
            if (!anchor || ![anchor.x,anchor.y].every(Number.isFinite)
                    || token.width>output.width || token.height>output.height) return false;
            const at=Qt.point(Math.max(0,Math.min(output.width-token.width,anchor.x-token.width/2)),
                Math.max(0,Math.min(output.height-token.height,anchor.y+12)));
            const destination=separateParkPoint(token,at,target);
            if (!destination || !target.park(token,destination)) return false;
        }
        status=mini ? (encoderAvailable ? "SLIDE BLANK UP TO LOAD" : "ATRAC1 ENCODER UNAVAILABLE")
            : "SLIDE BLANK DATAPLAY UP / NO AUDIO";
        return true;
    }
    function liftGlassStock(key,center,pointer) {
        if (!canSetOutGlassStock(key) || !center || !pointer
                || ![center.x,center.y,pointer.x,pointer.y].every(Number.isFinite)) return null;
        const mini=key==="stock:blank-minidisc";
        const token=mini ? Disc.blank(pixelsPerMm) : Disc.blankDataPlay(pixelsPerMm);
        const target=looseFor(token);
        const anchor=Qt.point(center.x-token.width/2,center.y-token.height/2);
        if (anchor.x<0 || anchor.y<0 || anchor.x+token.width>output.width
                || anchor.y+token.height>output.height || !target.takeOut(token,anchor,pointer)) return null;
        status=mini ? (encoderAvailable ? "SLIDE BLANK UP TO LOAD" : "ATRAC1 ENCODER UNAVAILABLE")
            : "SLIDE BLANK DATAPLAY UP / NO AUDIO";
        return target;
    }
    function canRecord() {
        return !formatBlocked && ready && mechanismClear && transportIdle && !!recordableBlank && !pending
            && (dataPlayBlank ? dataPlayEncoderAvailable && captureOwner?.canDataPlayRecord === true
                && typeof captureOwner?.startDataPlayCapture==="function"
                : encoderAvailable && captureOwner?.canMiniDiscRecord === true
                && typeof captureOwner?.startMiniDiscCapture==="function");
    }
    function record() {
        return canRecord() && (dataPlayBlank ? captureOwner.startDataPlayCapture(dataPlayBlank)
            : captureOwner.startMiniDiscCapture(blank));
    }
    function finishRecord() {
        return recording && (dataPlayBlank
            ? typeof captureOwner?.stopDataPlayCapture==="function" && captureOwner.stopDataPlayCapture(dataPlayBlank)
            : typeof captureOwner?.stopMiniDiscCapture==="function" && captureOwner.stopMiniDiscCapture(blank));
    }
    function recordingFinished(expected, receipt) {
        if (!expected || expected!==recordableBlank || pending || formatBlocked || !ready || !mechanismClear || !receipt
                || !receipt.uri?.startsWith("file:///")) return false;
        const data=expected===dataPlayBlank;
        if (data ? receipt.kind!=="dataplay-aac" || receipt.codec!=="aac" || receipt.format!=="m4a"
                : receipt.kind!=="minidisc-atrac1" || receipt.codec!=="atrac1" || receipt.format!=="aea") return false;
        const path=receipt.path;
        if (typeof path!=="string" || !path.startsWith("/")) return false;
        const issued=Disc.issue(Object.assign({},receipt,{name:path.split("/").pop()}),loaded.scale);
        return issued ? command("recorded",Object.freeze(Object.assign({},issued,{id:expected.id}))) : false;
    }
    function canPlay() {
        return !formatBlocked && ready && transportIdle && !!loaded && !blank && !Disc.isBlankDataPlay(loaded) && outputReady && !playing && !pending;
    }
    function play() {
        if (!canPlay()) return false;
        if (paused && playbackUri && playLease.running) { player.play(); return true; }
        if (playLease.running) return false;
        const exact=loaded;
        pending={op:"play",cart:exact,output};
        playLease.exec(["/usr/bin/python3","-B",Quickshell.shellPath("scripts/media/hifi_minidisc_source.py"),
            "--play-lease",exact.path,exact.identity]);
        return true;
    }
    function pause() { if (playing) player.pause(); }
    function stop() {
        player.stop();
        playbackUri="";
        if (pending?.op==="play") pending=null;
        if (playLease.running) playLease.running=false;
    }
    function canEjectLoaded(expected=loaded) {
        if (!expected || expected!==loaded || !ready || !mechanismClear || recording || pending) return false;
        const target=looseFor(expected);
        return !target.token && !target.desktopResumeHold && !target.portableGrabActive
            && !!separateParkPoint(expected,exitPoint(expected),target);
    }
    function eject(expected=loaded) {
        if (!canEjectLoaded(expected)) return false;
        const exact=expected;
        const origin=parkPoint(exact,0);
        const target=looseFor(exact);
        const destination=separateParkPoint(exact,exitPoint(exact),target);
        if (!destination || !target.park(exact,destination,origin)) return false;
        stop();
        loaded=null;
        status="";
        return true;
    }
    function parkPoint(cart,offset) {
        if (!cart || !output || portOnOutput.width < cart.width) return null;
        const p=Qt.point(portOnOutput.x+(portOnOutput.width-cart.width)/2,portOnOutput.y+offset);
        return p.x>=0 && p.y>=0 && p.x+cart.width<=output.width && p.y+cart.height<=output.height ? p : null;
    }
    // Prefer the normal downward exit. Near the output edge, keep the
    // whole cartridge visible rather than silently refusing to dispense.
    // If there is not even room for a short exit, present it above the
    // mouth, away from the slot lip and available to grab.
    function exitPoint(cart) {
        const normal=parkPoint(cart,20);
        if (normal || !cart || !output || portOnOutput.width < cart.width) return normal;
        const shortOffset=Math.floor(output.height-cart.height-portOnOutput.y);
        if (shortOffset >= 4) return parkPoint(cart,shortOffset);
        return parkPoint(cart,-cart.height-12);
    }
    function canSeatOptical(source=dataPortable) {
        return opticalIntakeReady && !pending && source.looseLayerState?.allowsWorkDrop!==false && source.parkedOutput===output
            && Disc.isDataPlay(source.token)
            && Disc.entrance(source.token,source.pose,opticalPortOnOutput);
    }
    function returnOptical(cart, mouth, exit, stagedY) {
        if (!Disc.isDataPlay(cart)) return false;
        const x=mouth.x-cart.width/2;
        const destination=separateParkPoint(cart,Qt.point(x,exit),dataPortable);
        return !!destination && dataPortable.park(cart,destination,Qt.point(x,Number.isFinite(stagedY) ? stagedY : mouth.y-cart.height+5));
    }
    function canSeat(source=portable) {
        return ready && mechanismClear && transportIdle && !pending && !loaded
            && !!output && source.looseLayerState?.allowsWorkDrop!==false && source.parkedOutput===output
            && Disc.px7FeedEntrance(source.token,source.pose,portOnOutput);
    }
    function previewCartridge(source) {
        opticalPreviewOwner=canSeatOptical(source) ? source : null;
        source.acceptsSeat=opticalPreviewOwner===source || canSeat(source);
    }
    function finishPx7CartridgeDrop(commit,source=portable) {
        const token=source.token;
        if (commit && opticalPreviewOwner===source && canSeatOptical(source)) {
            if (command("optical",token,source)) source.receiving=true;
        } else if (commit && canSeat(source)) {
            // The latest release pose is authoritative. A cached highlight
            // can neither admit an unsafe release nor reject a good one.
            if (Disc.isBlank(token) || Disc.isBlankDataPlay(token)) {
                if (source.retire(token)) {
                    loaded=token;
                    status=Disc.isBlankDataPlay(token) ? "BLANK DATAPLAY / AAC NOT READY"
                        : encoderAvailable ? "BLANK MINIDISC READY" : "ATRAC1 ENCODER UNAVAILABLE";
                }
            } else if (command("seat",token,source)) source.receiving=true;
        }
        source.acceptsSeat=false;
        if (opticalPreviewOwner===source) opticalPreviewOwner=null;
    }
    function interruptOwnedCapture() {
        if (recording && typeof captureOwner?.interruptCapture==="function")
            captureOwner.interruptCapture();
    }
    onReadyChanged: if (!ready) { cancelFileChoice(); interruptOwnedCapture(); stop(); }
    onMechanismClearChanged: if (!mechanismClear) { cancelFileChoice(); interruptOwnedCapture(); stop(); }
    onTransportIdleChanged: if (!transportIdle) stop()
    onOutputReadyChanged: if (!outputReady) stop()
    onPlaybackDeviceChanged: stop()
    AudioOutput { id: audio; muted: reader.muted || !reader.outputReady
        volume: Math.max(0,Math.min(100,reader.gainPercent))/100 }
    Binding {
        target: audio; property: "device"; value:reader.playbackDevice
        when:reader.outputReady; restoreMode:Binding.RestoreNone
    }
    MediaPlayer {
        id: player
        objectName:"mediaDeckPx7MiniDiscPlayer"
        source:reader.playbackUri
        audioOutput:reader.outputReady ? audio : null
        onMediaStatusChanged: if (mediaStatus===MediaPlayer.EndOfMedia) reader.stop()
        onErrorOccurred: {
            reader.status=reader.mediaBrand+" PLAYBACK UNAVAILABLE";
            reader.stop();
        }
    }
    Process {
        id:playLease
        stdinEnabled:true
        stdout:SplitParser {
            onRead: line => {
                const req=reader.pending;
                if (req?.op!=="play") return;
                reader.pending=null;
                let proof=null;
                try { if (line.length<=24000) proof=JSON.parse(line); } catch (_) {}
                if (reader.loaded!==req.cart || reader.output!==req.output || !reader.canPlay()
                        || !Disc.same(req.cart,proof) || !/^file:\/\/\/proc\/[0-9]+\/fd\/[0-9]+$/.test(proof.leaseUri)) {
                    reader.stop();
                    reader.status=reader.mediaBrand+" SOURCE UNAVAILABLE";
                    return;
                }
                reader.playbackUri=proof.leaseUri;
                player.play();
            }
        }
        onExited: {
            if (reader.pending?.op==="play") {
                reader.pending=null;
                reader.status=reader.mediaBrand+" SOURCE UNAVAILABLE";
            }
            if (reader.playbackUri) reader.stop();
        }
    }
    Process {
        id: probe
        objectName:"hifiMiniDiscSelectionWorker"
        property bool haveReply:false
        property bool exited:false
        property int code:-1
        property string reply:""
        stdout: StdioCollector {
            onStreamFinished: {
                probe.reply=text.length<=24000 ? text : "";
                probe.haveReply=true;
                probe.complete();
            }
        }
        onExited: (c,s) => {code=s===0?c:-1;exited=true;complete();}
        function complete() {
            if (!haveReply || !exited || !reader.pending) return;
            const req=reader.pending;
            reader.pending=null;
            if (req.source) req.source.receiving=false;
            if (reader.output!==req.output) return;
            if (req.op==="optical" ? !reader.opticalIntakeReady : !reader.ready || !reader.mechanismClear) return;
            let proof=null;
            try {if (code===0) proof=JSON.parse(reply);} catch (_) {}
            if (req.op==="choose") {
                if (code===1) return;
                const cart=Disc.issue(proof,req.pixelsPerMm);
                const target=reader.looseFor(cart);
                const place=reader.separateParkPoint(cart,reader.parkPoint(cart,20),target);
                if (!place || !target.park(cart,place)) {
                    reader.status=proof ? "CLEAR ROOM FOR CARTRIDGE" : "LOCAL CARTRIDGE AUDIO UNAVAILABLE";
                    return;
                }
                reader.status="SLIDE CARTRIDGE UP TO LOAD";
            } else if (req.op==="recorded") {
                if (reader.formatBlocked || reader.recordableBlank!==req.blank || !Disc.same(req.cart,proof)) {
                    reader.status="RECORDING NOT LOADED";
                    return;
                }
                if (Disc.isBlankDataPlay(req.blank)) reader.recordedDataPlayCart=req.cart;
                reader.loaded=req.cart;
                reader.status=reader.mediaBrand+" RECORDING READY";
            } else if (req.op==="optical") {
                if (req.source?.token===req.cart && reader.canSeatOptical(req.source)
                        && Disc.same(req.cart,proof) && reader.confirmOpticalSource(req.cart))
                    req.source.retire(req.cart);
            } else if (req.op==="seat") {
                if (req.source?.token!==req.cart || !reader.canSeat(req.source) || !Disc.same(req.cart,proof)) {
                    reader.status=(Disc.isDataPlay(req.cart) ? "DATAPLAY" : "MINIDISC")+" NOT LOADED";
                    return;
                }
                if (!req.source.retire(req.cart)) return;
                reader.loaded=req.cart;
                reader.status=reader.mediaBrand+" READY";
            }
        }
    }
    Component { id:portableArt; MediaDeckCartridgeFace { cartridge:portable.token } }
    Component { id:dataArt; MediaDeckCartridgeFace { cartridge:dataPortable.token } }
    Component { id:loadedArt; MediaDeckCartridgeFace { cartridge:reader.loaded } }
    MediaDeckLooseCassette {
        id: portable
        objectName:"mediaDeckPx7LooseMiniDisc"
        output:reader.output
        workingMode:typeof reader.workOnOutput==="function" ? reader.workOnOutput(token ? parkedOutput : output) : reader.workingMode
        warm:reader.ready
        receiptValid:payload=>Disc.valid(payload) && !reader.dataPlayKind(payload)
        payloadArtwork:portableArt
        cassetteCutouts:false
        mediaNoun:"PX-7 MiniDisc"
        onPoseDragged: reader.previewCartridge(portable)
        onPoseReleased: commit => reader.finishPx7CartridgeDrop(commit,portable)
    }
    MediaDeckLooseCassette {
        id: dataPortable
        objectName:"mediaDeckPx7LooseDataPlay"
        output:reader.output
        workingMode:typeof reader.workOnOutput==="function" ? reader.workOnOutput(token ? parkedOutput : output) : reader.workingMode
        warm:reader.ready
        receiptValid:payload=>Disc.valid(payload) && reader.dataPlayKind(payload)
        payloadArtwork:dataArt
        cassetteCutouts:false
        mediaNoun:"PX-7 DataPlay"
        onPoseDragged: reader.previewCartridge(dataPortable)
        onPoseReleased: commit => reader.finishPx7CartridgeDrop(commit,dataPortable)
    }
    // An exposed square carrier has its own native rectangular input
    // surface, independent of the hinged glass and round-only lift mask.
    // This surface owns the grab until release; its actual loose owner
    // receives the exact stock only after crossing the drag threshold.
    MediaDeckLooseCassette {
        id: glassStockOwner
        objectName:"mediaDeckPx7ExposedCartridge"
        output:reader.output
        warm:reader.ready
        receiptValid:payload=>false
        mediaNoun:"PX-7 exposed cartridge"
        mountedGrip:reader.glassStockGrip?.rect ?? Qt.rect(0,0,0,0)
        property var heldStock:null
        property var lifted:null
        property point start
        property bool attempted:false
        onMountedPressed: (pointer,button) => {
            const ticket=reader.glassStockGrip;
            heldStock=reader.glassStockAt?.(ticket,pointer) ? ticket : null;
            start=pointer; lifted=null;attempted=false;
        }
        onMountedMoved: pointer => {
            if (!heldStock) return;
            if (!attempted && Math.hypot(pointer.x-start.x,pointer.y-start.y)>=Math.max(9,Qt.styleHints?.startDragDistance ?? 9)) {
                attempted=true;
                if (reader.glassStockAt?.(heldStock,start))
                    lifted=reader.liftGlassStock(heldStock.media.entry,heldStock.center,start);
            }
            if (lifted) lifted.move(pointer);
        }
        onMountedReleased: (pointer,button) => {
            if (lifted) {
                lifted.move(pointer);
                lifted.finish(false);
            } else if (button===Qt.RightButton && heldStock
                    && Math.hypot(pointer.x-start.x,pointer.y-start.y)<=5
                    && reader.glassStockAt?.(heldStock,pointer)) reader.glassStockEject?.(heldStock);
            heldStock=null;lifted=null;
        }
        onMountedCanceled: {
            if (lifted) lifted.finish(false);
            heldStock=null;lifted=null;
        }
    }
    // The native mouth must remain independently hittable when either
    // loose cartridge is parked on a different workspace layer.
    MediaDeckLooseCassette {
        id: mouthOwner
        objectName:"mediaDeckPx7MountedCartridgeMouth"
        output:reader.output
        warm:reader.ready
        receiptValid:payload=>false
        mediaNoun:"PX-7 cartridge mouth"
        mountedGestureOnly: !!reader.loaded
        property var heldEject: null
        property var heldExternal: null
        property bool emptyRightPressed: false
        readonly property var rightOnlyButton: ({eject:Qt.RightButton})
        readonly property var rightOnlyAllowed: ({eject:reader.canEjectLoaded()})
        mountedAccessibleName: reader.loaded ? "PX-7 cartridge. Right-click to eject."
            : reader.externalMouthReceipt ? "PX-7 lower slot. Right-click to eject the seated disc."
            : "PX-7 MiniDisc slot. Left-click for a real blank MiniDisc, right-click to import compatible cartridge audio."
        mountedGrip: {
            if (!reader.ready || !reader.mechanismClear) return Qt.rect(0,0,0,0);
            const mouth=reader.portOnOutput;
            if (reader.loaded) return Qt.rect(mouth.x,mouth.y-8,mouth.width,8+reader.depthVisible);
            return reader.pending || (portable.token && !reader.externalMouthReceipt) ? Qt.rect(0,0,0,0) : Qt.rect(mouth.x,mouth.y-8,mouth.width,8);
        }
        onMountedPressed: (p,button) => {
            heldEject=Cartridge.press(reader.loaded,button,p.x,p.y,rightOnlyButton,rightOnlyAllowed);
            heldExternal=Cartridge.press(reader.externalMouthReceipt,button,p.x,p.y,rightOnlyButton,
                {eject:!reader.loaded && !reader.pending && !!reader.externalMouthReceipt});
            emptyRightPressed=button===Qt.RightButton && !reader.loaded && !reader.pending && !portable.token && !heldExternal;
        }
        onMountedCanceled: { heldEject=null; heldExternal=null; emptyRightPressed=false; }
        onMountedReleased: (p,button) => {
            const exact=heldEject, external=heldExternal, empty=emptyRightPressed;
            heldEject=null; heldExternal=null; emptyRightPressed=false;
            if (button===Qt.RightButton) {
                if (external) {
                    if (Cartridge.release(external,reader.externalMouthReceipt,button,rightOnlyButton,
                            {eject:!reader.loaded && !reader.pending && !!reader.externalMouthReceipt},
                            Cartridge.exceedsDrag(external,p.x,p.y))) reader.ejectExternalMouth?.(external.receipt);
                    return;
                }
                if (Cartridge.release(exact,reader.loaded,button,rightOnlyButton,rightOnlyAllowed,
                        Cartridge.exceedsDrag(exact,p.x,p.y))) reader.eject(exact.receipt);
                else if (empty && !reader.loaded && !reader.pending && !portable.token) reader.mouthClick();
            } else if (button===Qt.LeftButton && !reader.hasCart) reader.issueBlank();
        }
    }
    // Peg/mouth hardware stays with PX-7; the seated cartridge has only its tail visible.
    Item {
        visible: !!reader.loaded
        width:reader.loaded?.width ?? 0
        height:reader.depthVisible
        x:(reader.width-width)/2
        clip:true
        Loader {
            y:reader.depthVisible-(reader.loaded?.height ?? 0)
            width:parent.width; height:reader.loaded?.height ?? 0
            sourceComponent:loadedArt
        }
    }
    Rectangle {
        anchors.fill:parent
        visible:portable.acceptsSeat || dataPortable.acceptsSeat
        color:"transparent"
        border.color:"#d58fc5"
        radius:3
    }
}
