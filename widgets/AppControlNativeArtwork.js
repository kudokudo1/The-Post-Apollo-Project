.pragma library

// Keys are canonical, exact admitted apolloLaunchRoute identities, not names,
// packaging, search aliases, live window titles or commands.
function artwork(route, size) {
    const extent = Number(size) || 52;
    switch (route) {
    case "camera":
    case "zoom":
        return extent <= 24 ? "../assets/icons/camera-glyph-compact.svg"
                            : "../assets/icons/camera-glyph.svg";
    case "settings":
        return extent <= 24 ? "../assets/icons/settings-board-compact.svg"
             : extent <= 36 ? "../assets/icons/settings-board-weighted.svg"
                            : "../assets/icons/settings-board.svg";
    default:
        return "";
    }
}

function routeIdentity(route) {
    switch (route) {
    case "camera": return {ownerId:"camera", suffix:"SNAPSHOT"};
    case "zoom": return {ownerId:"camera", suffix:"ZOOM"};
    case "settings": return {ownerId:"cpu", suffix:"SETTINGS"};
    default: return null;
    }
}

function displayName(route, entries) {
    const identity = routeIdentity(route);
    if (!identity || !Array.isArray(entries)) return "";
    const owners = entries.filter(entry => entry && entry.widgetId === identity.ownerId);
    if (owners.length !== 1) return "";
    const name = String(owners[0].displayName || "").trim();
    return name ? name + " // " + identity.suffix : "";
}

// The desktop entry installed by Post Apollo itself is not a redirect;
// preserve its existing Exec/favorite identity while using its own artwork.
function installedArtwork(desktopId) {
    const id = String(desktopId || "").trim().toLowerCase().replace(/\.desktop$/, "");
    return id === "post-apollo-shelf" ? "../assets/shelf/shelf-s47.svg" : "";
}
