import QtQuick
import "../components"
import "forest/ui2" as PublicPreview

// Original Forest navigation hardware. The caller owns the entries and
// selection; compact mode shows modes without Tree icon, role or season.
Column {
    id: nav
    property var entries: []
    property int selectedIndex: -1
    property bool menuOpen: false
    property bool compact: false
    // Reuse the full Tree delegate in a narrow fixed identity rail.
    property bool narrowIdentity: false
    property real compactModeHeight: 34
    property alias selectorRepeater: treeSelectorRepeater
    signal selectionRequested(int index)
    spacing: 7
    Repeater {
        id: treeSelectorRepeater
        model: nav.entries
        DockButton {
            id: treeRow
            width: nav.width
            objectName: nav.narrowIdentity ? "forestNarrowTreeButton" : ""
            height: nav.compact ? nav.compactModeHeight : nav.narrowIdentity ? 78 : 59
            open: index === nav.selectedIndex
            // Three independent idle channels: identity sets the
            // outline/name/border ink; icon glow illuminates only
            // the image; spiritual glow illuminates name and button
            // border/perimeter. Shared hover/open states still win.
            readonly property color iconIdentityColor: modelData.identityColor
            readonly property color iconIdleGlowColor: modelData.iconIdleGlowColor
            readonly property color spiritualIdleGlowColor: modelData.spiritualIdleGlowColor
            readonly property color resolvedIconGlowColor:
                treeRow.open || treeRow.pressed || treeRow.hovered
                    ? treeRow.contentGlowColor : treeRow.iconIdleGlowColor
            normalForegroundColor: iconIdentityColor
            hoverForegroundColor: Colors.orange
            pressedForegroundColor: Colors.magenta
            normalDockGlowColor: spiritualIdleGlowColor
            normalContentGlowColor: spiritualIdleGlowColor
            // DockButton owns the two perimeter halos; separate
            // text and icon samples avoid duplicate full-row glow.
            contentGlowEnabled: false
            // The original DockButton supplies fill, pointer,
            // sampled glows and semantic state transitions. The
            // local 1px ring is the only visible border ink.
            // The corner accent is idle-only; energized states
            // become solid orange or magenta like DockButton.
            border.width: 0
            Accessible.name: modelData.name + (nav.compact ? " mode" : " Tree")
            ForestCornerGradientBorder {
                id: treeGradientBorder
                anchors.fill: parent
                baseColor: treeRow.foregroundColor
                accentColor: treeRow.energized
                    ? treeRow.foregroundColor : modelData.gradientAccentColor
                accentTopRight: modelData.gradientTopRight
                z: 4
            }
            onLeftClicked: nav.selectionRequested(index)

            Item {
                id: treeTitleRow
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.topMargin: nav.compact ? Math.max(0, (nav.compactModeHeight - 26) / 2) : 6
                anchors.leftMargin: 9
                anchors.rightMargin: 9
                height: nav.narrowIdentity ? 43 : nav.compact ? Math.min(26, nav.compactModeHeight) : 26

                Image {
                    id: treeGlyph
                    objectName: nav.narrowIdentity ? "forestNarrowTreeGlyph" : ""
                    visible: !nav.compact
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.verticalCenterOffset: nav.narrowIdentity ? -8 : 0
                    width: 26
                    height: 26
                    // Same vector silhouette in identity, hover,
                    // and open palettes: no overlay tint or font fallback.
                    source: nav.compact ? "" : Qt.resolvedUrl(
                        treeRow.open || treeRow.pressed
                        ? modelData.openIconPath
                        : treeRow.hovered
                          ? modelData.hoverIconPath : modelData.iconPath)
                    sourceSize: Qt.size(64, 64)
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                }

                TextHashGlow {
                    id: treeGlyphGlow
                    safeSource: treeGlyph
                    requestedVisible: nav.menuOpen && !nav.compact
                    foregroundColor: treeRow.foregroundColor
                    preferredGlowColor: treeRow.resolvedIconGlowColor
                    radius: 8
                    samples: 17
                    opacity: treeRow.contentGlowOpacity
                    z: -1
                }

                ForestGradientName {
                    id: treeName
                    anchors.left: nav.compact || nav.narrowIdentity ? parent.left : treeGlyph.right
                    anchors.leftMargin: nav.compact || nav.narrowIdentity ? 0 : 6
                    anchors.right: parent.right
                    anchors.rightMargin: nav.compact || nav.narrowIdentity ? 0 : 20
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.verticalCenterOffset: nav.narrowIdentity ? 12 : 0
                    height: nav.narrowIdentity ? 18 : nav.compact ? Math.min(26, nav.compactModeHeight) : 26
                    horizontalAlignment: nav.narrowIdentity ? Text.AlignHCenter : Text.AlignLeft
                    text: modelData.name
                    pixelSize: 12
                    bold: true
                    baseColor: treeRow.foregroundColor
                    accentColor: treeRow.energized
                        ? treeRow.foregroundColor : modelData.gradientAccentColor
                    accentTopRight: modelData.gradientTopRight
                }
                // Neutral until a separately approved lifecycle source exists.
                PublicPreview.PublicSeasonIndicator {
                    objectName: nav.compact ? "" : "forestTreeSeasonIndicator"
                    visible: !nav.compact
                    enabled: !nav.compact
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.verticalCenterOffset: nav.narrowIdentity ? -8 : 0
                    width: 16
                    height: 16
                }
                TextHashGlow {
                    id: treeNameGlow
                    safeSource: treeName
                    requestedVisible: nav.menuOpen
                    foregroundColor: treeRow.foregroundColor
                    preferredGlowColor: treeRow.contentGlowColor
                    radius: 7
                    samples: 13
                    opacity: treeRow.contentGlowOpacity
                    z: -1
                }
            }
            // Role labels use the same measured, tree-specific
            // idle gradient as the Tree name. Normal DockButton
            // hover/open foreground replaces both colors, so
            // selected roles stay solid magenta on yellow.
            ForestGradientName {
                id: treeRole
                visible: !nav.compact
                anchors.left: parent.left
                anchors.leftMargin: 9
                anchors.bottom: parent.bottom
                anchors.bottomMargin: nav.narrowIdentity ? 5 : 9
                width: parent.width - 18
                height: nav.narrowIdentity ? 24 : 12
                horizontalAlignment: nav.narrowIdentity ? Text.AlignHCenter : Text.AlignLeft
                text: modelData.role
                pixelSize: 9
                bold: false
                baseColor: treeRow.foregroundColor
                accentColor: treeRow.energized
                    ? treeRow.foregroundColor : modelData.gradientAccentColor
                accentTopRight: modelData.gradientTopRight
            }
        }
    }

}
