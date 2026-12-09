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
    property int borderGlowSourceWidth: 3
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

    // Sample only the transparent border outline, never the filled face.
    // GaussianBlur outputs the blurred sample alone, unlike DropShadow.
    // Disconnect the source when its window disappears, as in SafeDropShadow.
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
            Rectangle {
                id: borderGlowSource
                anchors.fill: parent
                // Offscreen sampling only. Never draw the thicker source
                // as a second crisp border on the visible button.
                visible: false
                color: "transparent"
                radius: dockButton.radius
                border.width: Math.max(dockButton.borderWidth, dockButton.borderGlowSourceWidth)
                border.color: dockButton.activeBorderGlowColor
            }

            GaussianBlur {
                objectName: "dockBorderBlurOnly"
                anchors.fill: borderGlowSource
                readonly property bool sourceAttached: borderGlowSource.Window.window !== null
                source: sourceAttached ? borderGlowSource : null
                visible: sourceAttached
                radius: Math.max(0, Math.min(12, dockButton.borderGlowSpread,
                    (Math.min(width, height) - dockButton.borderWidth - 2) / 2))
                samples: 2 * Math.ceil(radius) + 1
                opacity: dockButton.borderGlowOpacity
                transparentBorder: true
                cached: false
            }

            // Restore the authored line above the sampled effect.
            Rectangle {
                anchors.fill: parent
                color: "transparent"
                radius: dockButton.radius
                border.width: dockButton.borderWidth
                border.color: dockButton.activeBorderColor
            }
        }
    }

    RectangularShadow {
        anchors.fill: parent

        spread: dockButton.softGlowSpread
        z: -2

        visible: dockButton.softGlowEnabled && dockButton.color.a === 1
            && dockButton.softGlowOpacity > 0
        opacity: dockButton.softGlowOpacity
        color: dockButton.dockGlowColor
    }

    RectangularShadow {
        anchors.fill: parent

        spread: dockButton.wideGlowSpread
        z: -3

        visible: dockButton.wideGlowEnabled && dockButton.color.a === 1
            && dockButton.wideGlowOpacity > 0
        opacity: dockButton.wideGlowOpacity
        color: dockButton.dockGlowColor
    }
}
