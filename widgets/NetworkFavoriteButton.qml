import QtQuick
import "../components"
import "../components/FavoritesFacePolicy.js" as Face
import qs.services.favorites

// Exact current favorite membership belongs to the existing local Favorites
// owner. The AppControl face animation is purely visual and never dispatches
// a network action.
ModeButton {
    id:button
    property string favoriteKey:""
    property var favoriteStore:FavoritesDefaultStore
    property bool motionActive:visible
    readonly property bool favorite:!!favoriteKey&&favoriteStore.favoriteKeys.includes(favoriteKey)
    width:42;height:28
    customArtwork:true;labelText:"";primaryGlowEnabled:false;labelGlowEnabled:false;bordered:true
    selected:favorite;interactive:!!favoriteKey&&favoriteStore.canEdit&&favoriteStore.acceptsKey(favoriteKey)
    opacity:interactive?1:.42
    activeFocusOnTab:interactive;keyboardActive:activeFocus&&!pointerInside
    Keys.onReturnPressed:if(interactive)triggered();Keys.onSpacePressed:if(interactive)triggered()
    Accessible.name:favorite?"Remove from Network Favorites":"Add to Network Favorites"
    Accessible.description:favoriteKey?"Local favorite only. No network connection action.":"Exact persistent identity unavailable."
    FavoritesFaceMotion{id:motion;objectName:"networkFavoriteMotion";active:button.motionActive&&button.interactive}
    Item{anchors.fill:parent
    GohuText{id:glyph;objectName:"networkFavoriteFace";anchors.fill:parent;anchors.margins:2;horizontalAlignment:Text.AlignHCenter;verticalAlignment:Text.AlignVCenter
        font.pixelSize:12;minimumPixelSize:8;fontSizeMode:Text.HorizontalFit
        text:Face.face(button.hovered,button.pressed,motion.clickPulse,motion.blinking)
        color:button.pressed?Colors.black:button.favorite?Colors.magenta:button.hovered?Colors.orange:Colors.cyan}
    ArtworkHashGlow{anchors.fill:glyph;safeSource:glyph;z:-1;requestedVisible:button.motionActive&&!button.pressed;stateOpacity:button.favorite?1:.65}}
    onTriggered:if(interactive){motion.pulse();favoriteStore.toggleFavorite(favoriteKey)}
}
