import QtQuick
import QtQuick.Shapes

// Native tintable vector rendering of the approved C10 SVG. The native
// geometry contract tests verify these exact paths against reset-ouroboros.svg.
Item {
    id: root
    property color ink: Colors.white
    // A filled glyph is presentation only. Existing owners opt into the
    // exact action signal, never a hover/pressed/busy-state inference.
    property var activationTarget: null
    property string activationMode: "triggered" // action | triggered
    property bool reducedMotion: false
    readonly property bool motionSuppressed: reducedMotion || !!activationTarget?.reducedMotion
    readonly property bool animationActive: turn.running
    readonly property real rotationAngle: rotor.rotation
    property int queuedTurns: 0
    signal revolutionFinished()

    function ownerAvailable() {
        return activationTarget && activationTarget.enabled !== false
            && activationTarget.available !== false
            && activationTarget.interactive !== false
            && activationTarget.enabledAction !== false;
    }
    function spinOnce() {
        if(!visible || motionSuppressed)return;
        if(turn.running){queuedTurns++;return;}
        rotor.rotation=0;turn.start();
    }
    function stopTurns() {
        queuedTurns=0;turn.stop();rotor.rotation=0;
    }
    onVisibleChanged: if(!visible)stopTurns()
    onMotionSuppressedChanged: if(motionSuppressed)stopTurns()
    onActivationTargetChanged: stopTurns()
    NumberAnimation {
        id:turn
        target:rotor;property:"rotation";from:0;to:360
        duration:500;easing.type:Easing.InOutCubic
        onFinished:{
            rotor.rotation=0;
            root.revolutionFinished();
            if(root.queuedTurns>0&&root.visible&&!root.motionSuppressed){
                root.queuedTurns--;turn.start();
            }
        }
    }
    Connections {
        target:root.activationTarget
        ignoreUnknownSignals:true
        // ActionButton emits clicked, leftClicked and triggered for one
        // pointer event. Use exactly its accepted LEFT activation; the
        // null-event alternatives cover existing keyboard/accessibility
        // routes, which dispatch precisely one of these signals directly.
        function onLeftClicked(event){
            if(root.activationMode==="action" && (event || root.ownerAvailable()))root.spinOnce();
        }
        function onClicked(event){
            if(root.activationMode==="action" && !event && root.ownerAvailable())root.spinOnce();
        }
        function onTriggered(event){
            if(root.activationMode==="triggered"){
                // The custom/ModeButton owner emits this only after its
                // own pointer/keyboard gate, even if the callback hides
                // or disables that owner synchronously.
                root.spinOnce();
            }else if(!event && root.ownerAvailable())root.spinOnce();
        }
    }
    Shape {
        id:rotor
        width:64
        height:64
        anchors.centerIn:parent
        scale: Math.min(root.width, root.height)/64
        ShapePath {
            strokeWidth: -1
            strokeColor: "transparent"
            fillColor:root.ink
            fillRule: ShapePath.OddEvenFill
            PathSvg { path: "M10.637 48.099 A26.750 26.750 0 0 1 41.149 6.863 Q41.47 6.98 41.70 6.79 L42.76 6.24 Q42.94 6.14 43.15 6.18 L50.8 7.98 Q51.05 8.04 51.24 8.06 Q52.10 8.30 52.78 10.32 L55.73 17.42 Q56.42 19.05 55.81 20.35 L54.202 24.255 L49.935 19.587 L50.548 25.882 L46.587 24.361 L42.733 23.645 L37.573 18.811 L36.017 15.224 A17.250 17.250 0 0 0 18.224 42.381 Z M47.642 11.579 L51.345 10.998 L52.729 14.774 L49.469 14.201 Z" }
            PathSvg { path: "M53.728 26.984 Q55.044 30.389 55.967 33.256 L51.973 33.047 Q53.283 29.763 53.728 26.984 Z" }
            PathSvg { path: "M56.001 35.801 A24.575 24.575 0 0 1 54.522 42.502 L49.356 40.093 A19.425 19.425 0 0 0 51.457 35.082 Z" }
            PathSvg { path: "M53.343 44.824 A25.200 25.200 0 0 1 48.391 51.534 L43.892 46.172 A18.800 18.800 0 0 0 48.372 41.837 Z" }
            PathSvg { path: "M46.315 53.223 A25.900 25.900 0 0 1 38.338 57.422 L36.306 49.271 A18.100 18.100 0 0 0 42.289 47.254 Z" }
            PathSvg { path: "M35.653 57.995 A26.475 26.475 0 0 1 25.994 58.016 L28.108 48.857 A17.525 17.525 0 0 0 34.470 49.577 Z" }
            PathSvg { path: "M23.291 57.293 A26.750 26.750 0 0 1 12.436 50.243 L19.384 43.764 A17.250 17.250 0 0 0 26.384 48.310 Z" }
        }
    }
}
