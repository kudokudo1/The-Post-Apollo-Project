import QtQuick
import QtMultimedia
import Quickshell
import Quickshell.Io
import "../components/Px7MiniDisc.js" as Disc
import "../components/MediaDeckCartridgeGestures.js" as Cartridge

Item {
    id: reader
    property bool workingMode:true
    // This mouth is also the physical round-disc exit. An empty cartridge
    // reader yields its existing right-click to the exact stack owner.
    property var externalMouthReceipt:null
    property var ejectExternalMouth:null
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
    property bool opticalPreview: false
    readonly property bool hasDataPlay: Disc.isDataPlay(loaded)
    readonly property string mediaBrand: hasDataPlay || Disc.isBlankDataPlay(loaded) ? "DATAPLAY" : "MINIDISC"
    required property var playbackDevice
    required property int gainPercent
    required property bool muted
    required property var captureOwner
    readonly property bool hasCart: !!loaded
    readonly property var blank: Disc.isBlank(loaded) ? loaded : null
    readonly property bool recording: !!blank && captureOwner?.capturedMiniDiscBlank === blank
        && captureOwner.busy
    readonly property bool encoderAvailable: captureOwner?.miniDiscEncodingAvailable === true
    readonly property bool playing: player.playbackState === MediaPlayer.PlayingState
    readonly property bool paused: player.playbackState === MediaPlayer.PausedState
    readonly property bool occupied: !!loaded || !!portable.token || !!pending
    readonly property real depthVisible: loaded ? Math.min(16,loaded.height*.24) : 0
    readonly property bool outputReady: !!String(playbackDevice?.id || "")
    property var loaded: null
    property var pending: null
    property string status: ""
    property string playbackUri: ""
    // Picker and proof callbacks carry both the exact cartridge and original output.
    function command(op, cart) {
        if (pending || (op==="optical" ? !opticalIntakeReady : !ready || !mechanismClear))
            return false;
        pending = { op, cart, output, pixelsPerMm, blank:reader.blank };
        probe.haveReply = probe.exited = false;
        probe.reply = "";
        const argv = ["/usr/bin/python3","-B",Quickshell.shellPath("scripts/media/hifi_minidisc_source.py")];
        if (op === "choose") argv.push("--choose");
        else argv.push("--verify",cart.path,cart.identity);
        probe.exec(argv);
        return true;
    }
    function mouthClick() {
        if (loaded) return eject();
        return !portable.token && command("choose",null);
    }
    function issueBlank() {
        if (!ready || !mechanismClear || occupied) return false;
        const token=Disc.blank(pixelsPerMm);
        const place=exitPoint(token);
        if (!place || !portable.park(token,place)) return false;
        status=encoderAvailable ? "SLIDE BLANK UP TO LOAD" : "ATRAC1 ENCODER UNAVAILABLE";
        return true;
    }
    property bool formatBlocked: false
    readonly property string blankDataPlayStockState: Disc.isBlankDataPlay(loaded) ? "seated"
        : Disc.isBlankDataPlay(portable.token) ? "out" : "stock"
    readonly property bool canUseDataPlayStock: ready && mechanismClear && transportIdle && !pending
        && !loaded && !portable.portableGrabActive && (blankDataPlayStockState === "out" || !occupied)
    function useDataPlayStock() {
        if (!canUseDataPlayStock) return false;
        if (blankDataPlayStockState === "out") {
            const exact=portable.token;
            if (!Disc.isBlankDataPlay(exact) || portable.parkedOutput!==output || !portable.retire(exact)) return false;
            status="";
            return true;
        }
        const token=Disc.blankDataPlay(pixelsPerMm);
        const place=exitPoint(token);
        if (!place || !portable.park(token,place)) return false;
        status="SLIDE BLANK DATAPLAY UP / NO AUDIO";
        return true;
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
        return glassStockAvailable(key) && !!output && !loaded && !portable.token
            && !portable.portableGrabActive;
    }
    function setOutGlassStock(key, visibleExit) {
        if (!canSetOutGlassStock(key)) return false;
        const mini=key==="stock:blank-minidisc";
        const token=mini ? Disc.blank(pixelsPerMm) : Disc.blankDataPlay(pixelsPerMm);
        const mouth=portOnOutput;
        const normal=ready && mechanismClear && !pending ? exitPoint(token) : null;
        if (normal && normal.y>=mouth.y+4) {
            const origin=Qt.point(normal.x,mouth.y-token.height);
            if (!portable.park(token,normal,origin,-1,0,mouth.y)) return false;
        } else {
            // The mouth may be covered or offscreen. Present the exact
            // blank beside the visible module without interfering with it.
            const anchor=visibleExit;
            if (!anchor || ![anchor.x,anchor.y].every(Number.isFinite)
                    || token.width>output.width || token.height>output.height) return false;
            const at=Qt.point(Math.max(0,Math.min(output.width-token.width,anchor.x-token.width/2)),
                Math.max(0,Math.min(output.height-token.height,anchor.y+12)));
            if (!portable.park(token,at)) return false;
        }
        status=mini ? (encoderAvailable ? "SLIDE BLANK UP TO LOAD" : "ATRAC1 ENCODER UNAVAILABLE")
            : "SLIDE BLANK DATAPLAY UP / NO AUDIO";
        return true;
    }
    function canRecord() {
        return !formatBlocked && ready && mechanismClear && transportIdle && !!blank && !pending && encoderAvailable
            && captureOwner?.canMiniDiscRecord === true
            && typeof captureOwner?.startMiniDiscCapture==="function";
    }
    function record() { return canRecord() && captureOwner.startMiniDiscCapture(blank); }
    function finishRecord() {
        return recording && typeof captureOwner?.stopMiniDiscCapture==="function" && captureOwner.stopMiniDiscCapture(blank);
    }
    function recordingFinished(expected, receipt) {
        if (expected!==blank || pending || !ready || !mechanismClear || !receipt
                || receipt.kind!=="minidisc-atrac1" || receipt.codec!=="atrac1"
                || receipt.format!=="aea" || !/^file:\/\/\//.test(receipt.uri)) return false;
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
    function eject() {
        const exact=loaded;
        const origin=parkPoint(exact,0);
        const destination=exitPoint(exact);
        if (!exact || recording || pending || !destination || !portable.park(exact,destination,origin)) return false;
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
    function canSeatOptical() {
        return opticalIntakeReady && !pending && portable.parkedOutput===output
            && Disc.isDataPlay(portable.token)
            && Disc.entrance(portable.token,portable.pose,opticalPortOnOutput);
    }
    function returnOptical(cart, mouth, exit, stagedY) {
        if (!Disc.isDataPlay(cart)) return false;
        const x=mouth.x-cart.width/2;
        return portable.park(cart,Qt.point(x,exit),Qt.point(x,Number.isFinite(stagedY) ? stagedY : mouth.y-cart.height+5));
    }
    function canSeat() {
        return ready && mechanismClear && transportIdle && !pending && !loaded
            && !!output && portable.parkedOutput===output
            && Disc.px7FeedEntrance(portable.token,portable.pose,portOnOutput);
    }
    function finishPx7CartridgeDrop(commit) {
        const token=portable.token;
        if (commit && opticalPreview && canSeatOptical()) {
            if (command("optical",token)) portable.receiving=true;
        } else if (commit && canSeat()) {
            // The latest release pose is authoritative. A cached highlight
            // can neither admit an unsafe release nor reject a good one.
            if (Disc.isBlank(token) || Disc.isBlankDataPlay(token)) {
                if (portable.retire(token)) {
                    loaded=token;
                    status=Disc.isBlankDataPlay(token) ? "BLANK DATAPLAY / NO AUDIO"
                        : encoderAvailable ? "BLANK MINIDISC READY" : "ATRAC1 ENCODER UNAVAILABLE";
                }
            } else if (command("seat",token)) portable.receiving=true;
        }
        portable.acceptsSeat=false;
        opticalPreview=false;
    }
    function interruptOwnedCapture() {
        if (recording && typeof captureOwner?.interruptCapture==="function")
            captureOwner.interruptCapture();
    }
    onReadyChanged: if (!ready) { interruptOwnedCapture(); stop(); }
    onMechanismClearChanged: if (!mechanismClear) { interruptOwnedCapture(); stop(); }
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
            portable.receiving=false;
            if (reader.output!==req.output) return;
            if (req.op==="optical" ? !reader.opticalIntakeReady : !reader.ready || !reader.mechanismClear) return;
            let proof=null;
            try {if (code===0) proof=JSON.parse(reply);} catch (_) {}
            if (req.op==="choose") {
                if (code===1) return;
                const cart=Disc.issue(proof,req.pixelsPerMm);
                const place=reader.parkPoint(cart,20);
                if (!place || !portable.park(cart,place)) {
                    reader.status=proof ? "CLEAR ROOM FOR CARTRIDGE" : "LOCAL CARTRIDGE AUDIO UNAVAILABLE";
                    return;
                }
                reader.status="SLIDE CARTRIDGE UP TO LOAD";
            } else if (req.op==="recorded") {
                if (reader.blank!==req.blank || !Disc.same(req.cart,proof)) {
                    reader.status="RECORDING NOT LOADED";
                    return;
                }
                reader.loaded=req.cart;
                reader.status="MINIDISC RECORDING READY";
            } else if (req.op==="optical") {
                if (portable.token===req.cart && reader.canSeatOptical()
                        && Disc.same(req.cart,proof) && reader.confirmOpticalSource(req.cart))
                    portable.retire(req.cart);
            } else if (req.op==="seat") {
                if (portable.token!==req.cart || !reader.canSeat() || !Disc.same(req.cart,proof)) {
                    reader.status=(Disc.isDataPlay(req.cart) ? "DATAPLAY" : "MINIDISC")+" NOT LOADED";
                    return;
                }
                reader.loaded=req.cart;
                portable.retire(req.cart);
                reader.status=reader.mediaBrand+" READY";
            }
        }
    }
    Component { id:portableArt; MediaDeckCartridgeFace { cartridge:portable.token } }
    Component { id:loadedArt; MediaDeckCartridgeFace { cartridge:reader.loaded } }
    MediaDeckLooseCassette {
        id: portable
        objectName:"mediaDeckPx7LooseMiniDisc"
        output:reader.output
        workingMode:typeof reader.workOnOutput==="function" ? reader.workOnOutput(token ? parkedOutput : output) : reader.workingMode
        warm:reader.ready
        receiptValid:Disc.valid
        payloadArtwork:portableArt
        cassetteCutouts:false
        mediaNoun:"PX-7 audio cartridge"
        mountedGestureOnly: !!reader.loaded
        property var heldEject: null
        property var heldExternal: null
        property bool emptyRightPressed: false
        readonly property var rightOnlyButton: ({eject:Qt.RightButton})
        readonly property var rightOnlyAllowed: ({eject:!!reader.loaded && reader.ready && reader.mechanismClear
            && !reader.recording && !reader.pending})
        mountedAccessibleName: reader.loaded ? "PX-7 cartridge. Right-click to eject."
            : reader.externalMouthReceipt ? "PX-7 lower slot. Right-click to eject the seated disc."
            : "PX-7 MiniDisc slot. Left-click for a real blank MiniDisc, right-click to import compatible cartridge audio."
        onPoseDragged: {
            reader.opticalPreview=reader.canSeatOptical();
            acceptsSeat=reader.opticalPreview || reader.canSeat();
        }
        onPoseReleased: commit => reader.finishPx7CartridgeDrop(commit)
        mountedGrip: {
            if (!reader.ready || !reader.mechanismClear) return Qt.rect(0,0,0,0);
            const mouth=reader.portOnOutput;
            if (reader.loaded) return Qt.rect(mouth.x,mouth.y-8,mouth.width,8+reader.depthVisible);
            return reader.occupied ? Qt.rect(0,0,0,0) : Qt.rect(mouth.x,mouth.y-8,mouth.width,8);
        }
        onMountedPressed: (p,button) => {
            heldEject=Cartridge.press(reader.loaded,button,p.x,p.y,rightOnlyButton,rightOnlyAllowed);
            heldExternal=Cartridge.press(reader.externalMouthReceipt,button,p.x,p.y,rightOnlyButton,
                {eject:!reader.loaded && !reader.occupied && !!reader.externalMouthReceipt});
            emptyRightPressed=button===Qt.RightButton && !reader.loaded && !reader.occupied && !heldExternal;
        }
        onMountedCanceled: { heldEject=null; heldExternal=null; emptyRightPressed=false; }
        onMountedReleased: (p,button) => {
            const exact=heldEject, external=heldExternal, empty=emptyRightPressed;
            heldEject=null; heldExternal=null; emptyRightPressed=false;
            if (button===Qt.RightButton) {
                if (external) {
                    if (Cartridge.release(external,reader.externalMouthReceipt,button,rightOnlyButton,
                            {eject:!reader.loaded && !reader.occupied && !!reader.externalMouthReceipt},
                            Cartridge.exceedsDrag(external,p.x,p.y))) reader.ejectExternalMouth?.(external.receipt);
                    return;
                }
                if (Cartridge.release(exact,reader.loaded,button,rightOnlyButton,rightOnlyAllowed,
                        Cartridge.exceedsDrag(exact,p.x,p.y))) reader.eject();
                else if (empty && !reader.loaded && !reader.occupied) reader.mouthClick();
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
        visible:portable.acceptsSeat
        color:"transparent"
        border.color:"#d58fc5"
        radius:3
    }
}
