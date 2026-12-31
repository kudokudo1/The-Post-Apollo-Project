import QtQuick
import "../components"
import qs.services.favorites

// Exact current favorite membership remains in the existing local owner.
// Use the AppControl result-list star, never the Favorites toolbar face.
FavoriteEntryStar {
    id: button
    // Keep the canonical 19px artwork and 30px vertical hit target;
    // only the Network list reserves a compact horizontal cell.
    width: 22
    property string favoriteKey: ""
    property var favoriteStore: FavoritesDefaultStore
    property bool motionActive: visible
    favorite: !!favoriteKey && favoriteStore.favoriteKeys.includes(favoriteKey)
    interactive: !!favoriteKey && favoriteStore.canEdit && favoriteStore.acceptsKey(favoriteKey)
    favoriteInk: Colors.magenta
    favoriteGlowInk: Colors.magenta
    glowActive: motionActive
    opacity: interactive ? 1 : .42
    activeFocusOnTab: interactive
    Accessible.name: favorite ? "Remove from Network Favorites" : "Add to Network Favorites"
    Accessible.description: favoriteKey ? "Local favorite only. No network connection action." : "Exact persistent identity unavailable."
    onToggleRequested: if (interactive) favoriteStore.toggleFavorite(favoriteKey)
}
