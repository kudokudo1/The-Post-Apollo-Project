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
            height: nav.compact || nav.narrowIdentity ? nav.compactModeHeight : 59
            open: index === nav.selectedIndex
            // Three independent idle channels: identity sets the
            // outline/name/border ink; icon glow illuminates only
            // the image; spiritual glow illuminates name and button
            // border/perimeter. Shared hover/open states still win.
            readonly property bool settingsArtwork: nav.compact && modelData.settingsArtwork === true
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
                baseColor: treeRow.settingsArtwork ? (treeRow.hovered && !treeRow.open && !treeRow.pressed ? Colors.orange : Colors.magenta) : treeRow.foregroundColor
                accentColor: treeRow.settingsArtwork ? treeGradientBorder.baseColor : treeRow.energized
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
                anchors.topMargin: nav.narrowIdentity ? 2 : nav.compact ? Math.max(0, (nav.compactModeHeight - 26) / 2) : 6
                anchors.leftMargin: nav.narrowIdentity ? 4 : 9
                anchors.rightMargin: nav.narrowIdentity ? 4 : 9
                height: nav.narrowIdentity ? 17 : nav.compact ? Math.min(26, nav.compactModeHeight) : 26

                Image {
                    id: treeGlyph
                    objectName: nav.narrowIdentity ? "forestNarrowTreeGlyph" : ""
                    visible: !nav.compact
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    width: nav.narrowIdentity ? 16 : 26
                    height: width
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

                Loader {
                    id: settingsBoard
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.max(1,Math.min(22,treeTitleRow.height-2))
                    height: width
                    active: treeRow.settingsArtwork
                    visible: active
                    sourceComponent: SettingsControlArtwork { activeInk: treeRow.open; hoverInk: treeRow.hovered }
                }
                ForestGradientName {
                    id: treeName
                    objectName: nav.narrowIdentity ? "forestNarrowTreeName" : ""
                    anchors.left: treeRow.settingsArtwork ? settingsBoard.right : nav.compact ? parent.left : treeGlyph.right
                    anchors.leftMargin: treeRow.settingsArtwork ? 3 : nav.compact ? 0 : 6
                    anchors.right: parent.right
                    anchors.rightMargin: nav.compact ? 0 : nav.narrowIdentity ? 19 : 20
                    anchors.verticalCenter: parent.verticalCenter
                    height: nav.narrowIdentity ? 17 : nav.compact ? Math.min(26, nav.compactModeHeight) : 26
                    horizontalAlignment: Text.AlignLeft
                    text: modelData.name
                    pixelSize: nav.narrowIdentity ? 11 : 12
                    bold: true
                    baseColor: treeRow.settingsArtwork ? Colors.white : treeRow.foregroundColor
                    accentColor: treeRow.settingsArtwork ? Colors.white : treeRow.energized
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
            // Measure the single-line role at its compact font size;
            // fit the complete text horizontally rather than wrap or elide.
            TextMetrics {
                id: narrowRoleMeasure
                font.family: "GohuFont 11 Nerd Font Mono"
                font.pixelSize: 8
                text: nav.narrowIdentity ? modelData.role : ""
            }
            ForestGradientName {
                id: treeRole
                objectName: nav.narrowIdentity ? "forestNarrowTreeRole" : ""
                visible: !nav.compact
                anchors.left: parent.left
                anchors.leftMargin: nav.narrowIdentity ? 3 : 9
                anchors.bottom: parent.bottom
                anchors.bottomMargin: nav.narrowIdentity ? 2 : 9
                readonly property real availableWidth: Math.max(1,parent.width - (nav.narrowIdentity ? 6 : 18))
                width: nav.narrowIdentity ? Math.max(availableWidth,Math.ceil(narrowRoleMeasure.advanceWidth)+2) : availableWidth
                height: 12
                transform: Scale {
                    xScale: nav.narrowIdentity ? Math.min(1,treeRole.availableWidth/treeRole.width) : 1
                    yScale: 1
                }
                horizontalAlignment: nav.narrowIdentity ? Text.AlignHCenter : Text.AlignLeft
                text: modelData.role
                pixelSize: nav.narrowIdentity ? 8 : 9
                bold: false
                baseColor: treeRow.foregroundColor
                accentColor: treeRow.energized
                    ? treeRow.foregroundColor : modelData.gradientAccentColor
                accentTopRight: modelData.gradientTopRight
            }
        }
    }

}
