import QtQuick

// Visual seat and exact lease on the existing Library player. This owner
// never launches a player, chooses an output, or issues commands on close.
QtObject {
    id: optical
    required property var player
    property bool selected: false
    property var pending: null
    property var seat: null
    property bool ejecting: false
    property string notice: ""
    readonly property bool activeSeat: player?.opticalCurrentMatches(seat) ?? false
    readonly property string status: notice || (pending ? "SEATING WAV / NO AUTOPLAY"
        : seat ? (player.opticalLoadedMatches(seat)
            ? (activeSeat && player.playbackState === "play" ? "PLAYING" : activeSeat && player.playbackState === "pause"
                ? "PAUSED" : "WAV SEATED / PRESS PLAY")
            : "WAV NOT AVAILABLE / RESEAT")
        : "HIGHLIGHT A LIBRARY WAV")

    function seatWav(ref, title) {
        if (pending || ejecting || !player?.cueOpticalWav(ref)) return false;
        selected = true;
        notice = "";
        pending = {ref,title:String(title || ref.id),route:player.routeKey,
                   epoch:player.ownerStamp(player.snapshot)?.epoch};
        return true;
    }
    function ordinaryLoadStarted() {
        selected = false;
        notice = "";
    }
    function takeLoadReceipt(ref) {
        const current = pending;
        if (!current) return false;
        pending = null;
        const target = player.playTarget(player.snapshot);
        if (!ref || ref.source !== current.ref.source || ref.id !== current.ref.id
                || player.routeKey !== current.route || player.ownerStamp(player.snapshot)?.epoch !== current.epoch
                || !target?.queueId || target.id !== ref.id || target.source !== ref.source) {
            seat = null;
            notice = "SEAT FAILED / HIGHLIGHT A WAV AND RETRY";
            return true;
        }
        seat = {ref:current.ref,title:current.title,route:current.route,epoch:current.epoch,queueId:target.queueId};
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
        seat = null;
        ejecting = false;
        // The exact WAV may still be cued in Library's queue. Keep optical
        // transport empty until the user deliberately Loads ordinary media.
        notice = "EJECTED / SEAT WAV OR LOAD A LIBRARY TRACK";
    }
    function eject() {
        if (!seat || pending || ejecting || player?.activeRequest) return false;
        if (player.routeKey === seat.route && (!player.snapshot?.session?.observed || player.errorText)) {
            player.refresh();
            notice = "CHECKING WAV PLAYER / PRESS EJECT AGAIN";
            return false;
        }
        if (!activeSeat) {
            clearSeat();
            return true;
        }
        if (!player.opticalTransport("stop",seat)) return false;
        ejecting = true;
        notice = "EJECT / STOPPING THIS WAV";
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
            }
        }
    }
}
