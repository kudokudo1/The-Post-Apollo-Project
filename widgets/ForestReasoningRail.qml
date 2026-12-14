import QtQuick
import "../components"

// The original Forest animated Coffee Bar. The mounting view owns
// expansion, Tree palette and reasoning preference authorization.
Item {
    id: root
    property bool menuOpen: false
    property bool reasoningRailExpanded: false
    property bool selectionEnabled: true
    property int selectedReasoningStep: 0
    property string interactionMode: "legacy"
    // Default is the original Cherry Tree palette; Forest binds its active Tree.
    property var activeTree: ({identityColor: Colors.white,
        iconIdleGlowColor: Colors.magenta, spiritualIdleGlowColor: Colors.magenta,
        gradientAccentColor: "#EE76B2", gradientTopRight: false})
    signal expandedRequested(bool expanded)
    signal chooseTreeReasoningStep(int step)
    function invalidateReasoningGesture() { reasoningSelectorSlider.cancelIndexPreview(); }
    onReasoningRailExpandedChanged: invalidateReasoningGesture()
    onSelectionEnabledChanged: invalidateReasoningGesture()
    onMenuOpenChanged: invalidateReasoningGesture()
    onVisibleChanged: invalidateReasoningGesture()
    enabled: root.menuOpen
    width: VisualLanguage.forestCoffeeWidth
    ActionButton {
        id: reasoningCoffeeButton
        objectName: "forestReasoningCoffee"
        // Inset the red close state INSIDE the slider's own
        // 40px frame/38px top cap. The surround is part of the
        // existing SelectorSlider, not another floating row.
        x: root.reasoningRailExpanded ? 4 : 0
        y: root.reasoningRailExpanded
           ? 4 : Math.max(0, parent.height - height)
        width: root.reasoningRailExpanded ? 32 : 40
        height: root.reasoningRailExpanded ? 30 : 40
        z: 40
        radius: 0
        acceptedButtons: Qt.LeftButton
        available: root.menuOpen
        interactive: root.menuOpen
        Accessible.name: root.reasoningRailExpanded
            ? "Close Forest reasoning slider"
            : "Open Forest reasoning slider"
        Accessible.description:
            "Coffee control expands or collapses the four-step local reasoning selector."
        onLeftClicked: {
            if (root.menuOpen)
                root.expandedRequested(!root.reasoningRailExpanded);
        }

        // Compact: Tree gradient + spiritual halo. Expanded:
        // standard close identity (red border/glyph/glow on
        // black, yellow hover, red pressed fill). The same
        // coffee and white stars stay present throughout.
        accentColor: root.reasoningRailExpanded
            ? Colors.red : root.activeTree.identityColor
        idleFillColor: Colors.black
        hoverFillColor: Colors.yellow
        pressedFillColor: root.reasoningRailExpanded
            ? Colors.red : Colors.magenta
        idleForegroundColor: accentColor
        hoverForegroundColor: root.reasoningRailExpanded
            ? Colors.red : root.activeTree.gradientAccentColor
        pressedForegroundColor: Colors.black
        idleBorderColor: accentColor
        hoverBorderColor: root.reasoningRailExpanded
            ? Colors.red : root.activeTree.gradientAccentColor
        pressedBorderColor: root.reasoningRailExpanded
            ? Colors.black : Colors.magenta
        // One sampled glow for the complete cup + ornament
        // cluster, in the active Tree's native icon-glow color.
        // This stays consistent in compact and red-close modes.
        idleContentGlowColor: root.activeTree.iconIdleGlowColor
        hoverContentGlowColor: root.activeTree.iconIdleGlowColor
        pressedContentGlowColor: root.activeTree.iconIdleGlowColor
        idleSoftGlowColor: root.reasoningRailExpanded
            ? Colors.red : root.activeTree.spiritualIdleGlowColor
        hoverSoftGlowColor: root.reasoningRailExpanded
            ? Colors.red : root.activeTree.gradientAccentColor
        pressedSoftGlowColor: root.reasoningRailExpanded
            ? Colors.red : Colors.magenta
        softGlowEnabled: true
        wideGlowEnabled: root.reasoningRailExpanded
        idleWideGlowColor: Colors.red
        hoverWideGlowColor: root.reasoningRailExpanded
            ? Colors.red : root.activeTree.gradientAccentColor
        pressedWideGlowColor: Colors.red
        // Source the ActionButton's *stable anchored* content
        // host rather than the nested OpacityMask cup. Directly
        // sampling the moving cup could leave a second-looking
        // red ghost when the close cap animates/resizes.
        // The host samples all four stars plus the cup together.
        // Keep a restrained, silhouette-following glyph glow.
        // The diffuse *front* wash uses the existing HaloGlow
        // primitive on a separate, non-sampled sibling plane.
        contentGlowEnabled: true
        contentGlowSource: contentItem
        contentGlowRadius: 7
        contentGlowSamples: 7
        contentGlowIdleOpacity: 0.34
        contentGlowHoverOpacity: 0.72
        // A black pressed glyph must not retain a colored ghost.
        contentGlowPressedOpacity: 0.0

        // Four physically separate white ornaments. Previously
        // the top/bottom combining marks were inside the gradient
        // coffee glyph and inherited its Tree/red coloring.
        // Close-button press uses black for ALL ornaments and
        // for the cup against the standard red pressed fill.
        Item {
            id: coffeeGlyph
            anchors.centerIn: parent
            width: root.reasoningRailExpanded ? 28 : 36
            height: root.reasoningRailExpanded ? 24 : 34
            // Idle remains white. Hover adopts the same solid
            // accent as the cup's active corner (Tree color
            // when compact, red when used as the close cap).
            // Red close press keeps the full artwork black.
            readonly property color starInk:
                reasoningCoffeeButton.pressed ? Colors.black
                : reasoningCoffeeButton.hovered
                  ? (root.reasoningRailExpanded
                      ? Colors.red
                      : root.activeTree.gradientAccentColor)
                  : Colors.white

            // The cup is the only gradient-filled text.
            ForestGradientName {
                id: coffeeGradientGlyph
                anchors.centerIn: parent
                width: root.reasoningRailExpanded ? 18 : 29
                height: parent.height
                anchors.verticalCenterOffset:
                    root.reasoningRailExpanded ? 3 : 0
                text: "☕︎"
                gradientText: text
                // The inset 32px red cap cannot fit a 26px cup
                // AND ornaments. Its 18px cup has a real margin.
                pixelSize: root.reasoningRailExpanded ? 17 : 26
                bold: false
                horizontalAlignment: Text.AlignHCenter
                baseColor: reasoningCoffeeButton.pressed
                    ? Colors.black
                    : root.reasoningRailExpanded
                      ? Colors.red : root.activeTree.identityColor
                accentColor: reasoningCoffeeButton.pressed
                    ? Colors.black
                    : root.reasoningRailExpanded
                      ? Colors.red : root.activeTree.gradientAccentColor
                accentTopRight: root.activeTree.gradientTopRight
            }
            GohuText {
                id: coffeeLeftStar
                anchors.left: parent.left
                anchors.leftMargin: root.reasoningRailExpanded ? 0 : 2
                anchors.verticalCenter: parent.verticalCenter
                width: root.reasoningRailExpanded ? 5 : 7
                height: root.reasoningRailExpanded ? 9 : 11
                text: "⊹"
                textFormat: Text.PlainText
                font.pixelSize: root.reasoningRailExpanded ? 7 : 11
                color: coffeeGlyph.starInk
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
            GohuText {
                id: coffeeRightStar
                anchors.right: parent.right
                anchors.rightMargin: root.reasoningRailExpanded ? 0 : 2
                anchors.verticalCenter: parent.verticalCenter
                width: root.reasoningRailExpanded ? 5 : 7
                height: root.reasoningRailExpanded ? 9 : 11
                text: "⭑"
                textFormat: Text.PlainText
                font.pixelSize: root.reasoningRailExpanded ? 7 : 10
                color: coffeeGlyph.starInk
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
            GohuText {
                id: coffeeTopStar
                anchors.horizontalCenter: parent.horizontalCenter
                // Clear the smaller red cup rather than
                // rendering on top of it.
                y: root.reasoningRailExpanded ? -2 : 2
                width: root.reasoningRailExpanded ? 6 : 8
                height: root.reasoningRailExpanded ? 7 : 10
                text: "✦"
                textFormat: Text.PlainText
                font.pixelSize: root.reasoningRailExpanded ? 7 : 9
                color: coffeeGlyph.starInk
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
            GohuText {
                id: coffeeBottomRightStar
                anchors.right: parent.right
                anchors.rightMargin: root.reasoningRailExpanded ? 0 : 8
                anchors.bottom: parent.bottom
                anchors.bottomMargin: root.reasoningRailExpanded ? 0 : 4
                width: root.reasoningRailExpanded ? 5 : 8
                height: root.reasoningRailExpanded ? 6 : 8
                text: "⋆"
                textFormat: Text.PlainText
                font.pixelSize: root.reasoningRailExpanded ? 6 : 9
                color: coffeeGlyph.starInk
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
        }

        Behavior on x {
            NumberAnimation {
                duration: 170
                easing.type: Easing.OutQuad
            }
        }
        Behavior on width {
            NumberAnimation {
                duration: 170
                easing.type: Easing.OutQuad
            }
        }
        Behavior on y {
            NumberAnimation {
                duration: 170
                easing.type: Easing.OutQuad
            }
        }
        Behavior on height {
            NumberAnimation {
                duration: 170
                easing.type: Easing.OutQuad
            }
        }
    }

    // Post-Apollo's existing front-layer rectangular wash.
    // Unlike coffeeInnerGlow this is NOT a filled ellipse and
    // is deliberately NOT parented inside contentItem (which
    // ActionButton samples for the independent glyph shadow).
    // This is the same 10px / .07-.09 wide-wash family used
    // on DockButton / model fruit, now in the Tree's icon hue.
    HaloGlow {
        id: coffeeFrontWash
        anchors.fill: reasoningCoffeeButton
        z: 42
        spread: 10
        color: root.activeTree.iconIdleGlowColor
        glowEnabled: root.menuOpen
            && !reasoningCoffeeButton.pressed
        baseOpacity: reasoningCoffeeButton.hovered ? 0.09 : 0.07
    }

    // The same Forest border gradient used on Tree buttons
    // outlines the compact control. Open state uses the
    // ordinary red close-button border instead.
    ForestCornerGradientBorder {
        anchors.fill: reasoningCoffeeButton
        lineWidth: 1
        baseColor: root.activeTree.identityColor
        accentColor: root.activeTree.gradientAccentColor
        accentTopRight: root.activeTree.gradientTopRight
        // On compact hover, expose ActionButton's solid Tree
        // gradient-accent border. Idle keeps the original ring.
        visible: !root.reasoningRailExpanded
            && !reasoningCoffeeButton.hovered
            && !reasoningCoffeeButton.pressed
        z: 41
    }

    SelectorSlider {
        id: reasoningSelectorSlider
        anchors.left: parent.left
        // The selector fills the whole host. Its built-in
        // 38px top ruler/label area is replaced by the coffee
        // ActionButton's red close cap at y=0. No spacer or
        // distinct close-button row sits above the rail.
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: 40
        z: 10
        visible: root.reasoningRailExpanded
        selectorProfile: "index"
        indexInteraction: root.interactionMode
        count: 4
        currentIndex: 3 - root.selectedReasoningStep
        optionLabels: ["HIGH", "MED", "LOW", "NONE"]
        // Native number is suppressed only for this Forest
        // instance; the gradient name below replaces it.
        showIndexReadout: false
        accentColor: root.activeTree.identityColor
        handleColor: root.activeTree.identityColor
        handleGradientEnabled: true
        handleGradientBaseColor: root.activeTree.identityColor
        handleGradientAccentColor:
            root.activeTree.gradientAccentColor
        handleGradientTopRight:
            root.activeTree.gradientTopRight
        handleGlowColor:
            root.activeTree.spiritualIdleGlowColor
        activityGlowColor: root.activeTree.iconIdleGlowColor
        border.color: "transparent"
        sideLabel: ""
        enabledSlider: root.menuOpen && root.reasoningRailExpanded && root.selectionEnabled
        Accessible.name: "Forest reasoning level"
        Accessible.description:
            "Local Tree preference only; not connected to inference."
        onIndexRequested: function(index) {
            if (root.menuOpen && root.reasoningRailExpanded && root.selectionEnabled)
                root.chooseTreeReasoningStep(3 - index);
        }
    }

    ForestCornerGradientBorder {
        anchors.fill: reasoningSelectorSlider
        lineWidth: 1
        baseColor: root.activeTree.identityColor
        accentColor: root.activeTree.gradientAccentColor
        accentTopRight: root.activeTree.gradientTopRight
        visible: root.reasoningRailExpanded
        z: 20
    }

    // Replace the selector's old numeric footer and all
    // external labels with one Tree-gradient Gohu value.
    ForestGradientName {
        id: reasoningLevelInk
        anchors.horizontalCenter: reasoningSelectorSlider.horizontalCenter
        anchors.bottom: reasoningSelectorSlider.bottom
        anchors.bottomMargin: 6
        width: reasoningSelectorSlider.width
        height: 16
        text: ["HIGH", "MED", "LOW", "NONE"][
            reasoningSelectorSlider.currentIndex] || "NONE"
        gradientText: text
        pixelSize: 10
        bold: true
        horizontalAlignment: Text.AlignHCenter
        baseColor: root.activeTree.identityColor
        accentColor: root.activeTree.gradientAccentColor
        accentTopRight: root.activeTree.gradientTopRight
        visible: root.reasoningRailExpanded
        z: 22
    }
    TextHashGlow {
        safeSource: reasoningLevelInk
        requestedVisible: root.menuOpen && root.reasoningRailExpanded
        foregroundColor: root.activeTree.identityColor
        preferredGlowColor: root.activeTree.spiritualIdleGlowColor
        radius: 4
        samples: 9
        opacity: 0.78
        z: 21
    }

}
