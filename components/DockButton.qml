import QtQuick
import Quickshell
import QtQuick.Effects
import Qt5Compat.GraphicalEffects

Rectangle {
    id: dockButton

    // Arbitrary module artwork lives inside the reusable visual shell.
    default property alias contentData: contentHost.data

    property bool open: false
    property bool interactive: true
    property int acceptedButtons: Qt.LeftButton | Qt.RightButton

    // Fill + foreground state.
    property color closedFillColor: Colors.black
    property color openFillColor: Colors.yellow

    property color normalForegroundColor: Colors.white
    property color hoverForegroundColor: normalForegroundColor
    property color pressedForegroundColor: normalForegroundColor
    property color openForegroundColor: Colors.magenta

    // Ordinary dock glow identity: AppLauncher cyan -> orange -> magenta.
    // Specialized modules can override color while sharing numeric values.
    property color normalContentGlowColor: Colors.cyan
    property color hoverContentGlowColor: Colors.orange
    property color pressedContentGlowColor: Colors.magenta

    property color normalDockGlowColor: Colors.cyan
    property color hoverDockGlowColor: Colors.orange
    property color pressedDockGlowColor: Colors.magenta

    property color openGlowColor: Colors.magenta

    // Rising per-cluster content glow; sample texture is provisional.
    property real contentGlowIdleOpacity: 0.75
    property real contentGlowHoverOpacity: 0.95
    property real contentGlowPressedOpacity: 1.0
    property real contentGlowOpenOpacity: 1.0

    property real contentGlowIdleRadius: 14
    property real contentGlowActiveRadius: 14
    property real contentGlowHoverRadius: contentGlowActiveRadius
    property real contentGlowPressedRadius: contentGlowActiveRadius
    property real contentGlowOpenRadius: contentGlowActiveRadius

    property int contentGlowIdleSamples: 15
    property int contentGlowActiveSamples: 15
    property int contentGlowHoverSamples: contentGlowActiveSamples
    property int contentGlowPressedSamples: contentGlowActiveSamples
    property int contentGlowOpenSamples: contentGlowActiveSamples

    // Wi-Fi-derived rear halo numerical standard.
    property real softGlowIdleOpacity: 0.40
    property real softGlowHoverOpacity: 0.50
    property real softGlowPressedOpacity: 0.60
    property real softGlowOpenOpacity: 0.86
    property real softGlowSpread: 3
    property real softGlowBlur: 10

    // Original wide halo values, now on the rear chassis plane.
    property real wideGlowIdleOpacity: 0.07
    property real wideGlowHoverOpacity: 0.09
    property real wideGlowPressedOpacity: 0.12
    property real wideGlowOpenOpacity: 0.22
    property real wideGlowSpread: 10

    property bool contentGlowEnabled: true
    // Independent rear chassis glows. The opaque face is drawn above both.
    property bool softGlowEnabled: true
    property bool wideGlowEnabled: true

    // Semantic module border (opt-in). The border is its own layer: its color
    // need not match the artwork, fill or dock glow (Syntagma icon grammar
    // §8.1 layer independence). State rules copy ActionButton, as on the
    // Projector/Tomograph docks: idle = module identity, hover = orange,
    // press = magenta, open = magenta (open/press beat hover).
    property bool borderEnabled: false
    property int borderWidth: 1
    property color normalBorderColor: Colors.white
    property color hoverBorderColor: Colors.orange
    property color pressedBorderColor: Colors.magenta
    property color openBorderColor: Colors.magenta

    // Independent optional front perimeter glow; never a filled-face wash.
    property bool borderGlowEnabled: false

    // The glow sampled from the border line. Idle may differ from the line
    // itself (e.g. white border with cyan glow); active states follow the line.
    property color normalBorderGlowColor: normalBorderColor
    property color hoverBorderGlowColor: hoverBorderColor
    property color pressedBorderGlowColor: pressedBorderColor
    property color openBorderGlowColor: openBorderColor

    // ActionButton perimeter strengths, independent of rear chassis energy.
    property real borderGlowSpread: 4
    property real borderGlowIdleOpacity: 0.70
    property real borderGlowHoverOpacity: 0.80
    property real borderGlowPressedOpacity: 0.90
    property real borderGlowOpenOpacity: 1.00

    // Attach to one meaningful cluster, not an indiscriminate module-wide wash.
    // Distinct semantic clusters may own separate SafeDropShadows.
    property Item contentGlowSource: contentHost
    // Track a directly hosted dock mark by default. Custom nested artwork
    // retains the original cross-parent mapping until separately reviewed;
    // explicit false remains a compatibility escape hatch for legacy cases.
    property bool trackArtworkGlowLocally: true

    readonly property bool hovered: interactive && mouse.containsMouse
    readonly property bool pressed: interactive && mouse.pressed
    readonly property bool energized: open || pressed || hovered

    readonly property color foregroundColor: open
                                             ? openForegroundColor
                                             : pressed
                                             ? pressedForegroundColor
                                             : hovered
                                             ? hoverForegroundColor
                                             : normalForegroundColor

    readonly property color contentGlowColor: open
                                              ? openGlowColor
                                              : pressed
                                              ? pressedContentGlowColor
                                              : hovered
                                              ? hoverContentGlowColor
                                              : normalContentGlowColor

    readonly property color dockGlowColor: open
                                           ? openGlowColor
                                           : pressed
                                           ? pressedDockGlowColor
                                           : hovered
                                           ? hoverDockGlowColor
                                           : normalDockGlowColor

    readonly property real contentGlowOpacity: open
                                                ? contentGlowOpenOpacity
                                                : pressed
                                                ? contentGlowPressedOpacity
                                                : hovered
                                                ? contentGlowHoverOpacity
                                                : contentGlowIdleOpacity

    // Resolve the shared content-sample geometry once, so specialized
    // per-cluster effects use exactly the same numbers and state priority.
    readonly property real contentGlowRadius: open
                                               ? contentGlowOpenRadius
                                               : pressed
                                               ? contentGlowPressedRadius
                                               : hovered
                                               ? contentGlowHoverRadius
                                               : contentGlowIdleRadius

    readonly property int contentGlowSamples: open
                                              ? contentGlowOpenSamples
                                              : pressed
                                              ? contentGlowPressedSamples
                                              : hovered
                                              ? contentGlowHoverSamples
                                              : contentGlowIdleSamples

    readonly property real softGlowOpacity: open
                                             ? softGlowOpenOpacity
                                             : pressed
                                             ? softGlowPressedOpacity
                                             : hovered
                                             ? softGlowHoverOpacity
                                             : softGlowIdleOpacity

    readonly property real wideGlowOpacity: open
                                             ? wideGlowOpenOpacity
                                             : pressed
                                             ? wideGlowPressedOpacity
                                             : hovered
                                             ? wideGlowHoverOpacity
                                             : wideGlowIdleOpacity

    readonly property color activeBorderColor: pressed
                                               ? pressedBorderColor
                                               : open
                                               ? openBorderColor
                                               : hovered
                                               ? hoverBorderColor
                                               : normalBorderColor

    readonly property color activeBorderGlowColor: pressed
                                                   ? pressedBorderGlowColor
                                                   : open
                                                   ? openBorderGlowColor
                                                   : hovered
                                                   ? hoverBorderGlowColor
                                                   : normalBorderGlowColor

    readonly property real borderGlowOpacity: pressed
                                               ? borderGlowPressedOpacity
                                               : open
                                               ? borderGlowOpenOpacity
                                               : hovered
                                               ? borderGlowHoverOpacity
                                               : borderGlowIdleOpacity

    implicitWidth: 130
    implicitHeight: 50

    color: open ? openFillColor : closedFillColor
    clip: false

    border.width: borderEnabled ? borderWidth : 0
    border.color: activeBorderColor

    signal clicked(var mouseEvent)
    signal leftClicked(var mouseEvent)
    signal rightClicked(var mouseEvent)
    signal hoverEntered()
    signal hoverExited()
    signal wheel(var wheelEvent)

    // Explicit sibling face above both rear shadows. Retain the root's
    // Rectangle API for callers and keep the existing artwork plane above it.
    // Only cover an opaque face; do not introduce a new fill on translucent
    // specialty callers, for which rear illumination is deliberately gated.
    Rectangle {
        id: rearGlowFace
        objectName: "dockRearGlowFace"
        anchors.fill: parent
        z: 0
        visible: (dockButton.softGlowEnabled || dockButton.wideGlowEnabled)
            && dockButton.color.a === 1
        color: dockButton.color
        radius: dockButton.radius
        border.width: dockButton.border.width
        border.color: dockButton.border.color
    }

    // Keep artwork and its content glow on the same local stacking plane.
    Item {
        id: contentLayer

        anchors.fill: parent
        z: 0

        Item {
            id: contentHost

            anchors.fill: parent
            z: 0
        }

        SafeDropShadow {
            id: contentGlow

            readonly property bool artworkIsLocalSource:
                sourceAttached && dockButton.trackArtworkGlowLocally
                && dockButton.contentGlowSource.parent === contentHost
            readonly property point sourceOrigin:
                !sourceAttached ? Qt.point(0, 0)
                : artworkIsLocalSource
                  ? Qt.point(contentHost.x + dockButton.contentGlowSource.x,
                             contentHost.y + dockButton.contentGlowSource.y)
                  : dockButton.contentGlowSource.mapToItem(contentLayer, 0, 0)

            x: sourceOrigin.x
            y: sourceOrigin.y
            width: sourceAttached ? dockButton.contentGlowSource.width : 0
            height: sourceAttached ? dockButton.contentGlowSource.height : 0

            safeSource: dockButton.contentGlowSource

            horizontalOffset: 0
            verticalOffset: 0

            radius: dockButton.contentGlowRadius
            samples: dockButton.contentGlowSamples

            z: 2
            requestedVisible: dockButton.contentGlowEnabled
            opacity: dockButton.contentGlowOpacity
            color: dockButton.contentGlowColor

            transparentBorder: true
        }
    }

    MouseArea {
        id: mouse

        anchors.fill: parent
        z: 10

        enabled: dockButton.interactive
        hoverEnabled: true
        acceptedButtons: dockButton.acceptedButtons

        onEntered: {
            dockButton.hoverEntered();
        }

        onExited: {
            dockButton.hoverExited();
        }

        onClicked: function(mouseEvent) {
            dockButton.clicked(mouseEvent);

            if (mouseEvent.button === Qt.LeftButton)
                dockButton.leftClicked(mouseEvent);
            else if (mouseEvent.button === Qt.RightButton)
                dockButton.rightClicked(mouseEvent);
        }

        onWheel: function(wheelEvent) {
            dockButton.wheel(wheelEvent);
        }
    }

    // Native geometry shadows on the four perimeter edges, never the
    // entire filled face. Composite the light above the authored border.
    Loader {
        objectName: "dockButtonBorderGlow"
        anchors.fill: parent
        z: 3
        active: dockButton.borderEnabled && dockButton.borderGlowEnabled
            && dockButton.visible && dockButton.borderWidth > 0
            && dockButton.borderGlowOpacity > 0
            && dockButton.borderGlowSpread > 0
        visible: active
        sourceComponent: Item {
            id: frontGlow
            readonly property real lineWidth: Math.min(dockButton.borderWidth,
                width / 2, height / 2)
            readonly property real reach: Math.max(0, Math.min(12,
                dockButton.borderGlowSpread,
                (Math.min(width, height) - lineWidth - 2) / 2))

            readonly property real cornerRadius: Math.max(0, Math.min(
                dockButton.radius, width / 2, height / 2))
            readonly property real arcRadius: Math.max(0, cornerRadius - lineWidth / 2)

            Repeater {
                model: 4
                delegate: RectangularShadow {
                    required property int index
                    readonly property bool horizontal: index < 2
                    x: horizontal ? frontGlow.cornerRadius
                        : (index === 2 ? 0 : frontGlow.width - width)
                    y: horizontal ? (index === 0 ? 0 : frontGlow.height - height)
                        : Math.max(frontGlow.lineWidth, frontGlow.cornerRadius)
                    width: horizontal ? Math.max(0, frontGlow.width - 2 * frontGlow.cornerRadius)
                        : frontGlow.lineWidth
                    height: horizontal ? frontGlow.lineWidth
                        : Math.max(0, frontGlow.height - 2 * Math.max(frontGlow.lineWidth, frontGlow.cornerRadius))
                    blur: frontGlow.reach
                    spread: 0
                    radius: 0
                    color: dockButton.activeBorderGlowColor
                    opacity: dockButton.borderGlowOpacity
                }
            }

            // Three short chords per quarter-circle preserve the rounded
            // perimeter without returning to a sampled texture or face wash.
            // Square modules allocate no additional corner effects.
            Repeater {
                model: frontGlow.arcRadius > 0 ? 12 : 0
                delegate: RectangularShadow {
                    required property int index
                    readonly property int corner: Math.floor(index / 3)
                    readonly property real angle: (corner * 90 + (index % 3 + 0.5) * 30) * Math.PI / 180
                    readonly property real cx: corner === 0 || corner === 3
                        ? frontGlow.width - frontGlow.cornerRadius : frontGlow.cornerRadius
                    readonly property real cy: corner < 2
                        ? frontGlow.height - frontGlow.cornerRadius : frontGlow.cornerRadius
                    readonly property real chordRadius: frontGlow.arcRadius * Math.cos(Math.PI / 12)
                    width: 2 * frontGlow.arcRadius * Math.sin(Math.PI / 12)
                    height: frontGlow.lineWidth
                    x: cx + chordRadius * Math.cos(angle) - width / 2
                    y: cy + chordRadius * Math.sin(angle) - height / 2
                    rotation: angle * 180 / Math.PI + 90
                    blur: frontGlow.reach
                    spread: 0
                    radius: 0
                    color: dockButton.activeBorderGlowColor
                    opacity: dockButton.borderGlowOpacity
                }
            }
        }
    }

    RectangularShadow {
        anchors.fill: parent

        radius: dockButton.radius
        blur: dockButton.softGlowBlur
        spread: dockButton.softGlowSpread
        z: -2

        visible: dockButton.softGlowEnabled && dockButton.color.a === 1
            && dockButton.softGlowOpacity > 0
        opacity: dockButton.softGlowOpacity
        color: dockButton.dockGlowColor
    }

    RectangularShadow {
        anchors.fill: parent

        radius: dockButton.radius
        spread: dockButton.wideGlowSpread
        z: -3

        visible: dockButton.wideGlowEnabled && dockButton.color.a === 1
            && dockButton.wideGlowOpacity > 0
        opacity: dockButton.wideGlowOpacity
        color: dockButton.dockGlowColor
    }
}
