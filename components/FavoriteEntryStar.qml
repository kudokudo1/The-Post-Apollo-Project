import QtQuick

// Extracted from AppControl's result-list favoriteStarButton. A compact
// hollow/filled star, not the animated face used by the Favorites toolbar.
Item {
    id: star
    width: 30
    height: 30
    property bool favorite: false
    property bool interactive: true
    property bool colorReady: true
    property bool forceFavoriteInk: false
    property bool glowActive: visible
    property color favoriteInk: Colors.white
    property color favoriteGlowInk: Colors.cyan
    readonly property bool hovered: pointer.containsMouse
    property bool removalFlash: false
    signal pointerEntered()
    signal toggleRequested()
    Accessible.role: Accessible.Button
    Accessible.name: favorite ? "Remove favorite" : "Add favorite"
    function toggle() {
        if (!interactive) return;
        const wasFavorite = favorite;
        toggleRequested();
        if (wasFavorite) {
            removalFlash = true;
            removalFlashTimer.restart();
        }
    }
    Timer {
        id: removalFlashTimer
        interval: 240
        repeat: false
        onTriggered: star.removalFlash = false
    }
    GohuText {
        id: glyph
        objectName: "favoriteEntryStarGlyph"
        anchors.centerIn: parent
        text: star.favorite ? "✦" : "✧"
        font.pixelSize: 19
        color: star.favorite && (star.colorReady || star.forceFavoriteInk) ? star.favoriteInk : star.removalFlash ? Colors.black : Colors.white
        opacity: star.favorite && star.colorReady || star.removalFlash ? 1.0 : 0.62
    }
    SafeDropShadow {
        anchors.fill: glyph
        safeSource: glyph
        requestedVisible: star.glowActive
        horizontalOffset: 0
        verticalOffset: 0
        radius: star.favorite || star.removalFlash ? 8 : 5
        samples: 5
        opacity: !star.glowActive ? 0 : star.favorite && star.colorReady ? 0.58 : star.removalFlash ? 0.72 : (star.hovered ? 0.20 : 0.08)
        color: star.favorite && (star.colorReady || star.forceFavoriteInk) ? star.favoriteGlowInk : star.removalFlash ? Colors.red : Colors.white
        transparentBorder: true
    }
    MouseArea {
        id: pointer
        anchors.fill: parent
        enabled: star.interactive
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton
        preventStealing: true
        onEntered: star.pointerEntered()
        onClicked: mouse => { mouse.accepted = true; star.toggle(); }
    }
    Keys.onReturnPressed: star.toggle()
    Keys.onSpacePressed: star.toggle()
}
