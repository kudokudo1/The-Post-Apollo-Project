import QtQuick
import QtQuick.Shapes

// Passive status artwork. The owner supplies an explicit lifecycle phase and
// a measured normalized progress (negative/NaN means unknown). Neither
// elapsed time, hover, nor a click can advance or complete the tail.
Item {
    id: root
    property color ink: Colors.cyan
    property color failureInk: Colors.red
    property string phase: "idle" // idle, running, success, failure, cancelled
    property real progress: -1
    property bool reducedMotion: false
    readonly property bool animationActive: visible && phase === "running" && !reducedMotion
    readonly property real normalizedProgress: isFinite(progress) && progress >= 0 && progress <= 1 ? progress : -1
    // Track only an actual running operation. On failure freeze its last
    // measured progress; when remounted on an already-failed receipt, the
    // owner may supply that receipt's measured value directly. Subsequent
    // progress changes cannot alter a settled failure.
    QtObject {
        id: lifecycle
        property bool initialized: false
        property bool observedRun: false
        property real lastMeasured: -1
        property real failedProgress: -1
    }
    function applyPhase() {
        if (phase === "running") {
            lifecycle.observedRun = true;
            lifecycle.lastMeasured = normalizedProgress;
            lifecycle.failedProgress = -1;
        } else if (phase === "failure") {
            lifecycle.failedProgress = lifecycle.observedRun
                ? lifecycle.lastMeasured : normalizedProgress;
        } else {
            lifecycle.observedRun = false;
            lifecycle.lastMeasured = -1;
            lifecycle.failedProgress = -1;
        }
    }
    Component.onCompleted: { lifecycle.initialized = true; applyPhase(); }
    onPhaseChanged: if (lifecycle.initialized) applyPhase()
    onNormalizedProgressChanged: if (lifecycle.initialized && phase === "running" && normalizedProgress >= 0)
        lifecycle.lastMeasured = normalizedProgress
    readonly property real displayedProgress: phase === "failure" ? lifecycle.failedProgress
        : phase === "running" ? normalizedProgress : -1
    // Final tip requires verified success, even when a measured 100%
    // operation fails during settlement. Cancellation is hollow, not red.
    readonly property int filledTailCount: phase === "success" ? 6
        : displayedProgress >= 0 ? Math.min(5, Math.floor(displayedProgress * 6)) : 0
    readonly property color activeInk: phase === "failure" ? failureInk : ink
    readonly property alias rotationAngle: rotor.rotation
    Shape {
        id: rotor
        objectName: "loadingOuroborosRotor"
        width:64
        height:64
        anchors.centerIn:parent
        scale: Math.min(root.width, root.height)/64
        RotationAnimation on rotation {
            from: 0; to: 360
            duration: 1600
            loops: Animation.Infinite
            running: root.animationActive
            onStopped: rotor.rotation = 0
        }
        // Exact C10 continuous head/body, including the original eye cut.
        ShapePath {
            strokeWidth: -1
            strokeColor: "transparent"
            fillColor: root.activeInk
            fillRule: ShapePath.OddEvenFill
            PathSvg { path: "M10.637 48.099 A26.750 26.750 0 0 1 41.149 6.863 Q41.47 6.98 41.70 6.79 L42.76 6.24 Q42.94 6.14 43.15 6.18 L50.8 7.98 Q51.05 8.04 51.24 8.06 Q52.10 8.30 52.78 10.32 L55.73 17.42 Q56.42 19.05 55.81 20.35 L54.202 24.255 L49.935 19.587 L50.548 25.882 L46.587 24.361 L42.733 23.645 L37.573 18.811 L36.017 15.224 A17.250 17.250 0 0 0 18.224 42.381 Z M47.642 11.579 L51.345 10.998 L52.729 14.774 L49.469 14.201 Z" }
        }
        ShapePath {
            strokeWidth: -1
            strokeColor: "transparent"
            fillColor: root.activeInk
            fillRule: ShapePath.OddEvenFill
            // Segment 6: body-adjacent first, tip last. The interior
            // is a sampled inward offset of the approved inset stroke.
            PathSvg { path: "M53.728 26.984 Q55.044 30.389 55.967 33.256 L51.973 33.047 Q53.283 29.763 53.728 26.984 Z" + (root.filledTailCount >= 6 ? "" : " M54.001 29.789 L53.286 27.927 L53.536 28.588 L53.779 29.238 L54.013 29.878 L54.239 30.507 L54.458 31.124 L54.669 31.731 L54.871 32.327 L55.066 32.912 L54.916 32.450 L53.048 32.352 L52.928 32.661 L53.169 32.006 L53.392 31.360 L53.598 30.724 L53.787 30.098 L53.959 29.480 L54.112 28.872 L54.249 28.273 L54.368 27.683 Z") }
        }
        ShapePath {
            strokeWidth: -1
            strokeColor: "transparent"
            fillColor: root.activeInk
            fillRule: ShapePath.OddEvenFill
            // Segment 5: body-adjacent first, tip last. The interior
            // is a sampled inward offset of the approved inset stroke.
            PathSvg { path: "M56.001 35.801 A24.575 24.575 0 0 1 54.522 42.502 L49.356 40.093 A19.425 19.425 0 0 0 51.457 35.082 Z" + (root.filledTailCount >= 5 ? "" : " M54.956 36.825 L54.931 36.646 L54.800 37.264 L54.603 38.056 L54.377 38.841 L54.125 39.618 L53.846 40.386 L53.471 41.312 L53.534 40.745 L51.408 39.753 L50.876 40.264 L51.232 39.382 L51.478 38.707 L51.700 38.023 L51.898 37.332 L52.072 36.634 L52.175 36.153 L52.043 36.364 Z") }
        }
        ShapePath {
            strokeWidth: -1
            strokeColor: "transparent"
            fillColor: root.activeInk
            fillRule: ShapePath.OddEvenFill
            // Segment 4: body-adjacent first, tip last. The interior
            // is a sampled inward offset of the approved inset stroke.
            PathSvg { path: "M53.343 44.824 A25.200 25.200 0 0 1 48.391 51.534 L43.892 46.172 A18.800 18.800 0 0 0 48.372 41.837 Z" + (root.filledTailCount >= 4 ? "" : " M51.583 45.516 L51.670 45.213 L51.234 45.846 L50.644 46.632 L50.021 47.392 L49.368 48.125 L48.685 48.831 L47.821 49.652 L48.234 49.014 L46.418 46.849 L45.478 47.191 L46.292 46.417 L46.877 45.812 L47.437 45.184 L47.970 44.533 L48.475 43.860 L48.796 43.394 L48.465 43.643 Z") }
        }
        ShapePath {
            strokeWidth: -1
            strokeColor: "transparent"
            fillColor: root.activeInk
            fillRule: ShapePath.OddEvenFill
            // Segment 3: body-adjacent first, tip last. The interior
            // is a sampled inward offset of the approved inset stroke.
            PathSvg { path: "M46.315 53.223 A25.900 25.900 0 0 1 38.338 57.422 L36.306 49.271 A18.100 18.100 0 0 0 42.289 47.254 Z" + (root.filledTailCount >= 3 ? "" : " M44.032 53.058 L44.387 52.668 L43.684 53.078 L42.753 53.568 L41.802 54.016 L40.832 54.423 L39.846 54.787 L38.622 55.178 L39.506 54.667 L38.671 51.317 L37.333 51.183 L38.479 50.816 L39.293 50.516 L40.094 50.180 L40.879 49.810 L41.648 49.405 L42.116 49.132 L41.477 49.270 Z") }
        }
        ShapePath {
            strokeWidth: -1
            strokeColor: "transparent"
            fillColor: root.activeInk
            fillRule: ShapePath.OddEvenFill
            // Segment 2: body-adjacent first, tip last. The interior
            // is a sampled inward offset of the approved inset stroke.
            PathSvg { path: "M35.653 57.995 A26.475 26.475 0 0 1 25.994 58.016 L28.108 48.857 A17.525 17.525 0 0 0 34.470 49.577 Z" + (root.filledTailCount >= 2 ? "" : " M33.436 56.588 L34.108 56.380 L33.174 56.446 L32.053 56.474 L30.932 56.451 L29.814 56.377 L28.700 56.251 L27.412 56.046 L28.496 56.068 L29.477 51.820 L28.210 51.163 L29.367 51.347 L30.256 51.447 L31.148 51.507 L32.042 51.525 L32.936 51.503 L33.557 51.459 L32.696 51.325 Z") }
        }
        ShapePath {
            strokeWidth: -1
            strokeColor: "transparent"
            fillColor: root.activeInk
            fillRule: ShapePath.OddEvenFill
            // Segment 1: body-adjacent first, tip last. The interior
            // is a sampled inward offset of the approved inset stroke.
            PathSvg { path: "M23.291 57.293 A26.750 26.750 0 0 1 12.436 50.243 L19.384 43.764 A17.250 17.250 0 0 0 26.384 48.310 Z" + (root.filledTailCount >= 1 ? "" : " M22.010 54.562 L22.567 54.773 L21.195 54.154 L19.862 53.453 L18.575 52.672 L17.338 51.814 L16.156 50.882 L15.032 49.880 L15.452 50.302 L19.326 46.689 L18.679 46.036 L19.561 46.823 L20.489 47.555 L21.460 48.229 L22.471 48.842 L23.517 49.392 L24.595 49.878 L23.735 49.553 Z") }
        }
    }
}
