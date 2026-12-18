// Read-only projection from the selected MPD controller's loaded item and
// observed session. A queued file is not proof of playback or progress.
function seconds(value) {
    if ((typeof value !== "number" && typeof value !== "string")
            || (typeof value === "string" && !value.trim()))
        return -1;
    const number = Number(value);
    return Number.isFinite(number) && number >= 0 ? number : -1;
}

function project(loaded, session, observable, routeKey) {
    const ref = loaded && loaded.ref;
    if (!ref || ref.source !== "local-mpd" || typeof ref.id !== "string"
            || !/\.mp3$/i.test(ref.id))
        return null;

    const current = session && session.current;
    const queueId = loaded.queueId;
    const matched = !!(observable && session && session.observed === true
        && session.ownedByController === true && current && current.ref
        && queueId !== null && queueId !== undefined && String(queueId).length
        && String(current.queueId) === String(queueId)
        && current.ref.source === ref.source && current.ref.id === ref.id
        && (session.state === "play" || session.state === "pause"));
    const item = loaded.item || {};
    const duration = matched ? seconds(session.duration) : -1;
    const elapsed = matched ? seconds(session.elapsed) : -1;
    const hasProgress = duration > 0 && elapsed >= 0;

    return {
        identity: JSON.stringify([routeKey, ref.id, String(queueId)]),
        title: String((matched && current.title) || item.title || ref.id.split("/").pop()),
        artist: String((matched && current.artist) || item.artist || ""),
        album: String((matched && current.album) || item.album || ""),
        positionSeconds: hasProgress ? Math.min(elapsed, duration) : -1,
        durationSeconds: hasProgress ? duration : -1,
        playing: matched && session.state === "play"
    };
}
