import QtQuick

// Visual patching only. A fitted plug says nothing about routing authorization.
// Coordinates are in the owning deck's screen space, not a window's content.
QtObject {
    id: bank
    // Physical visuals on this output only. The rows below still own all
    // connector claims and have no dependency on these paint occluders.
    property var cordPaintOccluders: []
    property var cordShadowCasters: []
    property var rows: []
    property var reservations: ({})

    // Rebuilding a descriptor allocates a new JS object even when its seat,
    // role and owner have not changed. Only publish real geometry changes:
    // the consumers may read that same geometry when computing their poses.
    function publishGeometry(next) {
        const count = next.length;
        if (rows.length === count) {
            let equal = true;
            for (let i = 0; i < count && equal; ++i) {
                const old = rows[i], incoming = next[i];
                if (old === incoming) continue;
                if (!old || !incoming) { equal = false; break; }
                const keys = Object.keys(incoming);
                if (Object.keys(old).length !== keys.length) { equal = false; break; }
                for (const key of keys) {
                    if (!Object.prototype.hasOwnProperty.call(old,key)) { equal = false; break; }
                    const a = old[key], b = incoming[key];
                    if (a === b) continue;
                    if (key === "coveredContact" && a && b && a.point === b.point && a.axis === b.axis)
                        continue;
                    if (key === "nativeHeadSeat" && a && b && a.host === b.host && a.point === b.point)
                        continue;
                    equal = false;
                    break;
                }
            }
            if (equal) return;
        }
        rows = next;
    }

    // Audio uses accepted two-head claims, never an approach snap or cursor state.
    property var audioCableClaims: ({})
    function publishAudioCable(id, token, a, b, mode = "stereo") {
        if (!id) return;
        const prior = audioCableClaims[id];
        if (!a || !b || a === b || (mode !== "stereo" && mode !== "mono")) {
            if (prior?.token !== token) return;
            const dropped = Object.assign({}, audioCableClaims);
            delete dropped[id];
            audioCableClaims = dropped;
            return;
        }
        if (prior?.token === token && prior.a === a && prior.b === b && prior.mode === mode) return;
        audioCableClaims = Object.assign({}, audioCableClaims, {[id]:{token,a,b,mode}});
    }
    function audioCableFor(input) {
        const receiver = current(input);
        if (receiver?.role !== "in" || receiver?.audioSignal !== "stereo") return "";
        const candidates = [];
        for (const [wire,ends] of Object.entries(audioCableClaims)) {
            const other = ends.a === input ? ends.b : ends.b === input ? ends.a : "";
            const output = current(other);
            if (output?.role === "out" && output?.audioSignal === receiver.audioSignal
                    && (!output.audioDestination || output.audioDestination === input)
                    && /^[a-f0-9]{32}$/.test(output?.audioEpoch || ""))
                candidates.push({wire,port:other,epoch:output.audioEpoch,mode:ends.mode});
        }
        return candidates.length === 1 ? candidates[0] : null;
    }

    function audioSourceFor(input) {
        const source = audioCableFor(input);
        // Only the verified capture owner currently folds real PCM.
        // Never silently pass stereo to a monitor when MONO was selected.
        return source && (source.mode === "stereo"
            || (source.mode === "mono" && input === "px7:patch-1")) ? source : null;
    }
    function unsupportedMonoFor(input) {
        return input !== "px7:patch-1" && audioCableFor(input)?.mode === "mono";
    }

    function current(id) {
        if (!id) return null;
        const matches = rows.filter(s => s?.id === id);
        return matches.length === 1 ? matches[0] : null;
    }
    function reservedBy(id) {
        return Object.keys(reservations).find(plug => reservations[plug] === id) ?? "";
    }
    function available(socket, plug, kind) {
        return !!socket?.visible && canOccupy(socket, plug, kind);
    }
    function canOccupy(socket, plug, kind) {
        // This registry owns analog 3.5 mm sockets only. Existing callers
        // without a family tag are its legacy analog producers; a typed port
        // from any other registry can never become a candidate here.
        if (!socket?.id || socket.home === plug
                || (socket.connector && socket.connector !== "analog")) return false;
        if (socket.acceptedCable && (kind !== "cable" || plug !== socket.acceptedCable)) return false;
        if (kind === "speaker" && (socket.role !== "out" || socket.speakerClear === false)) return false;
        if (kind === "mic" && socket.role !== "in") return false;
        const occupant = reservedBy(socket.id) || socket.occupant;
        return !occupant || occupant === plug;
    }
    function nearest(plug, pointer, tip, limit, kind, accepts) {
        let best = null, distance = limit;
        for (const row of rows) {
            if ((accepts && !accepts(row.id)) || !available(row, plug, kind) || current(row.id) !== row) continue;
            const d = Math.min(Math.hypot(pointer.x - row.point.x, pointer.y - row.point.y),
                Math.hypot(tip.x - row.point.x, tip.y - row.point.y));
            if (d < distance || (best && d === distance && row.id < best.id)) {
                best = row;
                distance = d;
            }
        }
        return best;
    }
    function attach(plug, id, kind) {
        if (!plug || !available(current(id), plug, kind)) return false;
        const next = Object.assign({}, reservations);
        next[plug] = id;
        reservations = next;
        return true;
    }
    // Closed launcher adoption is a visual reservation, not an audio grant.
    // Resolve at release (not hover), against this registry's real rows.
    function attachClosedLauncher(plug, pointer, kind) {
        if (!plug || kind !== "cable" || !Number.isFinite(pointer?.x) || !Number.isFinite(pointer?.y))
            return false;
        const under = rows.filter(row => {
            const rect = row?.closedLauncherRect;
            return !!row?.closedLauncherOwner && row.visible === false && rect?.width > 0 && rect?.height > 0
                && pointer.x >= rect.x && pointer.x < rect.x + rect.width
                && pointer.y >= rect.y && pointer.y < rect.y + rect.height;
        });
        if (!under.length || under.some(row => row.closedLauncherOwner !== under[0].closedLauncherOwner))
            return false;
        const free = under.filter(row => current(row.id) === row && canOccupy(row, plug, kind)
            && (row.role === "in" || row.role === "out"));
        if (free.length !== 1) return false;
        const next = Object.assign({}, reservations);
        next[plug] = free[0].id;
        reservations = next;
        return true;
    }
    function detach(plug) {
        if (!(plug in reservations)) return;
        const next = Object.assign({}, reservations);
        delete next[plug];
        reservations = next;
    }
    // A claim outlives its paint row. Menus, reveal clips, and monitor
    // membership can go away without an unplug gesture.
    function hasFit(plug) { return !!plug && !!reservations[plug]; }
    function fitted(plug) { return hasFit(plug) ? current(reservations[plug]) : null; }
    function liveFit(plug) {
        const socket = fitted(plug);
        return socket && (socket.painted ?? socket.visible) === true ? socket : null;
    }
    function retreatFor(plug) {
        const row = fitted(plug);
        const point = row?.retreatPoint;
        return point && Number.isFinite(point.x) && Number.isFinite(point.y)
            && point.x >= 0 && point.y >= 0
            ? {point, axis: row.retreatAxis ?? Qt.point(0, 1)} : null;
    }

    function tipAt(origin, width, height, angle) {
        return Qt.point(origin.x + (angle === -90 ? 0 : angle === 90 ? width : width / 2),
            origin.y + (angle === 180 ? height : angle === 0 ? 0 : height / 2));
    }
    function pose(socket, diameter, length) {
        const angle = socket.angle;
        const side = angle === -90 || angle === 90;
        const width = side ? length : diameter, height = side ? diameter : length;
        const local = tipAt(Qt.point(0, 0), width, height, angle);
        return {x: socket.point.x - local.x, y: socket.point.y - local.y, width, height, angle};
    }
    // The nominal plug box includes six clear units ahead of the molded
    // shoulder. Align that painted shoulder to the collar's painted lip,
    // independently of the broader center point used by the drop magnet.
    function fittedSeat(socket, barrelScale, speaker) {
        const axis = normal(socket.angle);
        // The speaker's own male stop is at the zero edge; none of its
        // housing inserts. A cable instead has a clipped six-unit shoulder.
        const shoulder = speaker ? 0 : 6 * barrelScale;
        const lip = (speaker ? socket.speakerLip : null) ?? socket.jointPoint ?? Qt.point(socket.point.x + axis.x * shoulder,
            socket.point.y + axis.y * shoulder);
        return Qt.point(lip.x - axis.x * shoulder, lip.y - axis.y * shoulder);
    }
    // Once the shoulder meets a collar, the preview and release use the
    // exact same rotation. Easing belongs only to a plug still in free air.
    function contactAngle(socket, freeAngle) {
        return socket?.angle ?? freeAngle;
    }
    function fittingPose(socket, diameter, length, barrelScale, speaker) {
        return pose({point: fittedSeat(socket, barrelScale, speaker), angle: socket.angle},
            diameter, length);
    }
    function normal(angle) {
        if (angle === 0) return Qt.point(0, 1);
        if (angle === 180 || angle === -180) return Qt.point(0, -1);
        if (angle === 90) return Qt.point(-1, 0);
        if (angle === -90) return Qt.point(1, 0);
        const radians = angle * Math.PI / 180;
        return Qt.point(-Math.sin(radians), Math.cos(radians));
    }
    // Drag contact is the back of the barrel: rotating a free plug about
    // this hand point leaves the cord exactly where the cursor holds it.
    function tipForNeck(neck, angle, depth) {
        const axis = normal(angle);
        return Qt.point(neck.x - axis.x * depth, neck.y - axis.y * depth);
    }
    function startingMotion(angle) {
        return {x: 0, y: 0, vx: 0, vy: 0, angle};
    }
    function followMotion(previous, delta) {
        const dx = delta.x - previous.x, dy = delta.y - previous.y;
        if (Math.hypot(dx, dy) < 3) return previous;
        const oldLength = Math.hypot(previous.vx, previous.vy);
        const length = Math.hypot(dx, dy);
        // Directional smoothing, not distance smoothing. A fast pixel jump
        // cannot outweigh several recent samples just because it was large.
        const weight = oldLength && (previous.vx * dx + previous.vy * dy) / (oldLength * length) > -.7 ? .62 : 0;
        const vx = previous.vx * weight + dx / length * (1 - weight);
        const vy = previous.vy * weight + dy / length * (1 - weight);
        return {x: delta.x, y: delta.y, vx, vy,
            angle: Math.hypot(vx, vy) > .15 ? Math.atan2(vx, -vy) * 180 / Math.PI : previous.angle};
    }
    function proximity(socket, pointer, tip) {
        return Math.min(Math.hypot(pointer.x - socket.point.x, pointer.y - socket.point.y),
            Math.hypot(tip.x - socket.point.x, tip.y - socket.point.y));
    }
    function approach(plug, pointer, tip, home, previous, kind) {
        const range = 58;
        let next = nearest(plug, pointer, tip, range, kind);
        if (home?.visible && (!reservedBy(home.id) || reservedBy(home.id) === plug)
                && proximity(home, pointer, tip) < (next ? proximity(next, pointer, tip) : range))
            next = home;
        const old = current(previous?.id);
        const oldEligible = old && (old.home === plug && old.visible && !reservedBy(old.id)
            || available(old, plug, kind));
        if (oldEligible && proximity(old, pointer, tip) < range + 5
                && (!next || proximity(old, pointer, tip) <= proximity(next, pointer, tip) + 6))
            return old;
        return next;
    }
    // One held-contact solver for all analog owners. The caller supplies
    // its coordinate space and may constrain the guide to its exact home.
    // No reservation or audio may be touched here before accepted release.
    function stepGrab(previous, delta, pointer, options) {
        const motion = followMotion(previous, delta);
        const freeTip = options.rigidTip ?? tipForNeck(pointer, motion.angle, options.depth);
        const guide = options.guidedHome !== undefined ? options.guidedHome
            : options.canFit ? approach(options.plug, pointer, freeTip, options.home,
                options.previousGuide, options.kind) : null;
        const angle = guidedAngle(motion.angle, guide, pointer, freeTip);
        return {motion, guide, angle, contact: options.rigidTip ?? tipForNeck(pointer, angle, options.depth)};
    }
    function grabCandidate(plug, contact, limit, kind, enabled, accepts) {
        return enabled ? nearest(plug, contact, contact, limit, kind, accepts) : null;
    }

    // Recover a short missed frame only for the already guided socket.
    // Never widen direct capture or infer selection from a rotation alone.
    function sweptGrabCandidate(plug, guide, previous, contact, move, kind, retained) {
        const row = current(guide?.id);
        if (!row || !available(row, plug, kind) || !previous || !contact || !move) return null;
        const near = Math.hypot(contact.x-row.point.x, contact.y-row.point.y);
        if (near > 18) return null;
        if (retained === row.id) return row;
        const dx = contact.x-previous.x, dy = contact.y-previous.y;
        const travel = Math.hypot(dx,dy);
        if (travel < 4 || travel > 34 || Math.hypot(move.x,move.y) < 4
                || Math.hypot(dx-move.x,dy-move.y) > 8) return null;
        const t = ((row.point.x-previous.x)*dx + (row.point.y-previous.y)*dy) / (travel*travel);
        if (t <= 0 || t >= 1) return null;
        return Math.hypot(previous.x+dx*t-row.point.x, previous.y+dy*t-row.point.y) < 13 ? row : null;
    }

    function guidedAngle(motionAngle, guide, pointer, tip) {
        if (!guide) return motionAngle;
        const fraction = Math.max(0, Math.min(1, (58 - proximity(guide, pointer, tip)) / 44));
        const ease = fraction * fraction * (3 - 2 * fraction);
        const shortArc = ((guide.angle - motionAngle + 540) % 360) - 180;
        return motionAngle + ease * shortArc;
    }
}
