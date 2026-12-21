import QtQuick

// Visual seat and exact lease on the separate Optical player. This widget
// never launches a player, chooses an output, or issues commands on close.
QtObject {
    id: optical
    required property var player
    property bool selected: false
    property var pending: null
    property var seat: null
    property bool ejecting: false
    property string notice: ""
    signal ejected(var exactSeat)
    signal ejectFailed()
    readonly property bool activeSeat: player?.opticalCurrentMatches(seat) ?? false
    readonly property string status: notice || (pending ? "SEATING DISC / NO AUTOPLAY"
        : seat ? (player.opticalLoadedMatches(seat)
            ? (activeSeat && player.playbackState === "play" ? "PLAYING" : activeSeat && player.playbackState === "pause"
                ? "PAUSED" : "DISC SEATED / PRESS PLAY")
            : "DISC NOT AVAILABLE / RESEAT")
        : "HIGHLIGHT A LIBRARY DISC")

    function seatTrack(ref, title, parkedQueueId = "", coverPng = "", shelfSource = null) {
        if (pending || ejecting || !player?.cueOpticalTrack(ref,parkedQueueId)) return false;
        selected = true;
        notice = "";
        pending = {ref,title:String(title || ref.id),route:player.routeKey,
                   epoch:player.ownerStamp(player.snapshot)?.epoch,parkedQueueId,coverPng,shelfSource};
        return true;
    }
    function seatWav(ref, title) {
        return player?.isOpticalWav(ref) && seatTrack(ref,title);
    }
    function takeLoadReceipt(ref) {
        const current = pending;
        if (!current) return false;
        pending = null;
        const target = player.playTarget(player.snapshot);
        if (!ref || ref.source !== current.ref.source || ref.id !== current.ref.id
                || player.routeKey !== current.route || player.ownerStamp(player.snapshot)?.epoch !== current.epoch
                || !target?.queueId || target.id !== ref.id || target.source !== ref.source
                || (current.parkedQueueId && target.queueId !== current.parkedQueueId)) {
            seat = null;
            selected = false;
            notice = "SEAT FAILED / DRAG A DISC AND RETRY";
            return true;
        }
        seat = {ref:current.ref,title:current.title,route:current.route,epoch:current.epoch,queueId:target.queueId,coverPng:current.coverPng,shelfSource:current.shelfSource};
        notice = "";
        return true;
    }
    function canRun(action) {
        return !pending && !ejecting && player?.canOpticalTransport(action,seat);
    }
    function run(action) {
        if (!canRun(action)) return false;
        notice = "";
        return player.opticalTransport(action,seat);
    }
    function clearSeat() {
        const exact = seat;
        seat = null;
        ejecting = false;
        selected = false;
        notice = "EJECTED / DRAG ANOTHER DISC";
        if (exact) ejected(exact);
    }
    function eject() {
        if (!seat || pending || ejecting || player?.activeRequest) return false;
        if (player.routeKey === seat.route && (!player.snapshot?.session?.observed || player.errorText)) {
            player.refresh();
            notice = "CHECKING DISC PLAYER / PRESS EJECT AGAIN";
            return false;
        }
        if (!activeSeat) {
            clearSeat();
            return true;
        }
        if (!player.opticalTransport("stop",seat)) return false;
        ejecting = true;
        notice = "EJECT / STOPPING THIS DISC";
        return true;
    }
    property Connections receiptWatch: Connections {
        target: optical.player
        function onSnapshotChanged() {
            if (optical.ejecting && optical.player.snapshot?.session?.observed
                    && !optical.player.opticalCurrentMatches(optical.seat) && !optical.player.errorText) optical.clearSeat();
        }
        function onActiveRequestChanged() {
            if (optical.ejecting && !optical.player.activeRequest && optical.player.errorText) {
                optical.ejecting = false;
                optical.notice = "EJECT NOT CONFIRMED / RETRY";
                optical.ejectFailed();
            }
        }
    }
}
