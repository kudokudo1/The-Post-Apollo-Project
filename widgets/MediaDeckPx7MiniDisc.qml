import QtQuick
import QtMultimedia
import Quickshell
import Quickshell.Io
import "../components/Px7MiniDisc.js" as Disc

Item {
    id: reader
    required property var output
    required property bool ready
    required property bool mechanismClear
    required property bool transportIdle
    required property real pixelsPerMm
    required property rect portOnOutput
    required property var playbackDevice
    required property int gainPercent
    required property bool muted
    readonly property bool hasCart: !!loaded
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
        if (!ready || pending || !mechanismClear)
            return false;
        pending = { op, cart, output, pixelsPerMm };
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
    function canPlay() {
        return ready && transportIdle && !!loaded && outputReady && !playing && !pending;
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
        const destination=parkPoint(exact,20);
        if (!exact || pending || !destination || !portable.park(exact,destination,origin)) return false;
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
    function canSeat() {
        return ready && mechanismClear && transportIdle && !pending && !loaded
            && portable.parkedOutput===output && Disc.entrance(portable.token,portable.pose,portOnOutput);
    }
    onReadyChanged: if (!ready) stop()
    onMechanismClearChanged: if (!mechanismClear) stop()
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
            reader.status="AAC PLAYBACK UNAVAILABLE";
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
                    reader.status="MINIDISC SOURCE UNAVAILABLE";
                    return;
                }
                reader.playbackUri=proof.leaseUri;
                player.play();
            }
        }
        onExited: {
            if (reader.pending?.op==="play") {
                reader.pending=null;
                reader.status="MINIDISC SOURCE UNAVAILABLE";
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
            if (!reader.ready || !reader.mechanismClear || reader.output!==req.output) return;
            let proof=null;
            try {if (code===0) proof=JSON.parse(reply);} catch (_) {}
            if (req.op==="choose") {
                if (code===1) return;
                const cart=Disc.issue(proof,req.pixelsPerMm);
                const place=reader.parkPoint(cart,20);
                if (!place || !portable.park(cart,place)) {
                    reader.status=proof ? "CLEAR ROOM FOR MINIDISC" : "LOCAL AAC/M4A UNAVAILABLE";
                    return;
                }
                reader.status="SLIDE CARTRIDGE UP TO LOAD";
            } else if (req.op==="seat") {
                if (portable.token!==req.cart || !reader.canSeat() || !Disc.same(req.cart,proof)) {
                    reader.status="MINIDISC NOT LOADED";
                    return;
                }
                reader.loaded=req.cart;
                portable.retire(req.cart);
                reader.status="MINIDISC READY";
            }
        }
    }
    Component {
        id: art
        Image {
            source: Qt.resolvedUrl("../assets/media/aac-apollo-minidisc.svg")
            fillMode:Image.Stretch
            sourceSize:Qt.size(230,220)
        }
    }
    MediaDeckLooseCassette {
        id: portable
        objectName:"mediaDeckPx7LooseMiniDisc"
        output:reader.output
        warm:reader.ready
        receiptValid:Disc.valid
        payloadArtwork:art
        cassetteCutouts:false
        mediaNoun:"PX-7 MiniDisc"
        onPoseDragged: acceptsSeat=reader.canSeat()
        onPoseReleased: commit => {
            if (commit && acceptsSeat && reader.canSeat() && reader.command("seat",token))
                receiving=true;
            acceptsSeat=false;
        }
        mountedGrip: reader.ready && reader.loaded
            ? Qt.rect(reader.portOnOutput.x+(reader.portOnOutput.width-reader.loaded.width)/2,
                reader.portOnOutput.y,reader.loaded.width,reader.depthVisible) : Qt.rect(0,0,0,0)
        onMountedReleased: (p,button) => { if (button===Qt.RightButton) reader.eject(); }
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
            sourceComponent:art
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
