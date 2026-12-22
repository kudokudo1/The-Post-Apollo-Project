import QtQuick

// The pointer area owns Qt capture, this object owns a cable's visual
// lifetime, and the host adapter alone may authorize or write a route.
QtObject {
    id: grip
    property var context: null
    property var registry: null
    readonly property bool active: !!context
    property var motion: null
    property var guide: null
    property var candidate: null
    property var seatedAngle: null
    property var seatTip: null
    property point handPoint
    property point freeTip
    property real depth: 0
    property bool tracksNeck: false
    property bool easingArmed: false
    property real aimAngle: 0
    property real drawAngle: aimAngle
    property var parkedPose: null
    property rect outputClip: Qt.rect(0,0,0,0)
    property real sleeveSpan: 0
    property real sleeveLength: 0
    property real forwardPin: 0

    readonly property real angle: seatedAngle ?? candidate?.angle ?? drawAngle
    readonly property point tip: seatTip ?? constrainFreeTip(tracksNeck && registry?.tipForNeck
        ? registry.tipForNeck(handPoint, drawAngle, depth) : freeTip, drawAngle)

    function constrainFreeTip(point, angle) {
        if (!point || outputClip.width <= 0 || outputClip.height <= 0 || sleeveLength <= 0) return point;
        const r = angle*Math.PI/180;
        const start = Qt.point(point.x+Math.sin(r)*forwardPin,point.y-Math.cos(r)*forwardPin);
        const art = bounds(start,angle,sleeveSpan,sleeveLength+forwardPin);
        const dx = Math.max(outputClip.x-art.x, Math.min(0,outputClip.x+outputClip.width-art.x-art.width));
        const dy = Math.max(outputClip.y-art.y, Math.min(0,outputClip.y+outputClip.height-art.y-art.height));
        return Qt.point(point.x+dx,point.y+dy);
    }
    Behavior on drawAngle {
        enabled: grip.active && grip.easingArmed
        RotationAnimation { duration: 92; direction: RotationAnimation.Shortest; easing.type: Easing.OutCubic }
    }

    function copyPoint(p) { return Qt.point(p.x, p.y); }

    function begin(start, tracker) {
        if (active || !start?.key || !start.screen || !start.tip || !Number.isFinite(start.angle)) return false;
        registry = tracker ?? null;
        candidate = null;
        seatTip = null;
        seatedAngle = null;
        tracksNeck = false;
        freeTip = start.tip;
        handPoint = start.origin ?? start.tip;
        guide = null;
        motion = registry?.startingMotion?.(start.angle) ?? null;
        aimAngle = start.angle;
        context = {key: start.key, screen: start.screen, origin: copyPoint(handPoint),
            tip: copyPoint(start.tip), angle: start.angle};
        easingArmed = true;
        return true;
    }

    function sample(delta, pointer, options) {
        if (!active) return null;
        const config = Object.assign({}, options, {plug: context.key, previousGuide: guide});
        const state = registry?.stepGrab?.(motion, delta, pointer, config)
            ?? {motion: null, guide: null, angle: aimAngle, contact: config.rigidTip ?? pointer};
        motion = state.motion;
        guide = state.guide;
        return state;
    }

    function aim(pose) {
        if (!active) return false;
        handPoint = pose.point ?? handPoint;
        freeTip = pose.rigidTip ?? pose.point ?? freeTip;
        depth = Math.max(0, pose.depth ?? 0);
        tracksNeck = pose.trackNeck ?? !pose.rigidTip;
        seatTip = pose.seatTip ?? null;
        seatedAngle = pose.seatedAngle ?? null;
        candidate = pose.candidate ?? null;
        aimAngle = pose.angle;
        return true;
    }

    function finish(key, screen, dropped) {
        if (!active || context.key !== key) return null;
        const pose = dropped && context.screen === screen
            ? {key, screen, tip: copyPoint(grip.tip), angle: grip.angle, candidate: grip.candidate, dropped: true}
            : null;
        // Snapshot the eased art pose before invalidating the animation/contact.
        easingArmed = false;
        context = null;
        motion = null;
        guide = null;
        candidate = null;
        seatTip = null;
        seatedAngle = null;
        tracksNeck = false;
        return pose;
    }

    function finishOnOutput(key,screen,dropped,point) {
        const pose=finish(key,screen,dropped);
        if (!pose) return null;
        const inside=!!point && Number.isFinite(point.x) && Number.isFinite(point.y)
            && point.x >= 0 && point.y >= 0 && point.x < screen.width && point.y < screen.height;
        // The last move can contain a valid magnet even if the actual
        // release occurred off the original output. Keep a loose pose only.
        return Object.assign({},pose,{insideOutput:inside,
            tip:inside ? pose.tip : constrainFreeTip(pose.tip,pose.angle),
            candidate:inside ? pose.candidate : null});
    }

    function settle(pose, policy) {
        if (!pose?.dropped) return false;
        // Only the adapter can authorize exact audio or attachment mutation.
        const fitted = policy.commit?.(pose.candidate, pose) === true;
        if (fitted || policy.seated?.(pose) === true) {
            clearParking();
        } else {
            if (policy.place) park(policy.place(pose));
            else park(pose);
        }
        return fitted;
    }

    function park(pose) {
        if (!pose?.key || !pose.screen || !pose.tip || !Number.isFinite(pose.angle)) return false;
        parkedPose = Object.assign({}, pose, {tip: copyPoint(pose.tip), candidate: null});
        return true;
    }

    function parkedOn(key, screen) {
        return parkedPose?.key === key && parkedPose.screen === screen ? parkedPose : null;
    }

    function clearParking() { parkedPose = null; }

    function bounds(tip, angle, span, length) {
        const r = angle * Math.PI / 180;
        const x = -Math.sin(r), y = Math.cos(r);
        const dx = Math.abs(y) * span / 2, dy = Math.abs(x) * span / 2;
        return Qt.rect(tip.x + Math.min(0, x * length) - dx,
            tip.y + Math.min(0, y * length) - dy,
            2 * dx + Math.abs(x) * length, 2 * dy + Math.abs(y) * length);
    }

    function endpoint(visible, real, retreat) {
        // An occluded end remains a geometry hint, never an interactive head.
        return visible && real ? real : retreat ?? null;
    }
}
