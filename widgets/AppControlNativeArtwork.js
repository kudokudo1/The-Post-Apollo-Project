.pragma library

// Exact primary launch identity shared with the cold first-page presentation.
// The caller owns availability and the existing Zoom identity predicate.
function primaryRoute(source, alternate, acceptsSettings, acceptsCamera, acceptsCredenza, matchesZoom, acceptsDiscord) {
    if (!source || source._hiddenCommand || alternate) return "";
    if (typeof matchesZoom === "function" && matchesZoom(source.id)) return "zoom";
    const id = normalizedDesktopId(source.id);
    if (id === "org.gnome.settings" && acceptsSettings) return "settings";
    if (id === "org.gnome.snapshot" && acceptsCamera) return "camera";
    if (id === "post-apollo-shelf" && acceptsCredenza) return "credenza";
    if (acceptsDiscord && ["vesktop","dev.vencord.vesktop"].includes(id)) return "discord";
    return "";
}

function normalizedDesktopId(value) {
    return String(value || "").trim().toLowerCase().replace(/\.desktop$/, "");
}

// GNOME Clocks is a genuine installed external app, never the dock
// Clock/Time Machine owner. Accept the exact Flatpak DesktopEntry only.
function isClockDesktop(source) {
    return !!source && !source._hiddenCommand
        && normalizedDesktopId(source.id) === "org.gnome.clocks";
}
function isClockFlatpak(source) {
    if (!isClockDesktop(source)) return false;
    const command = source.command || [];
    // DesktopEntry.command is a Qt string-list wrapper on native QML.
    if (typeof command === "string" || !Number.isInteger(command.length) || command.length < 3) return false;
    const exe = String(command[0] || "").split("/").pop();
    return exe === "flatpak" && command[1] === "run"
        && command[command.length-1] === "org.gnome.clocks";
}

// Keys are canonical, exact admitted apolloLaunchRoute identities, not names,
// packaging, search aliases, live window titles or commands.
function artwork(route, size) {
    const extent = Number(size) || 52;
    switch (route) {
    case "camera":
    case "zoom":
        return extent <= 24 ? "../assets/icons/camera-glyph-compact.svg"
                            : "../assets/icons/camera-glyph.svg";
    case "credenza": return installedArtwork("post-apollo-shelf");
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
    case "camera": return {ownerId:"camera", suffix:"Snapshot"};
    case "zoom": return {ownerId:"camera", suffix:"Zoom"};
    case "settings": return {ownerId:"cpu", suffix:"Settings"};
    case "credenza": return {ownerId:"shelf", suffix:""};
    case "discord": return {ownerId:"social", suffix:"Discord"};
    default: return null;
    }
}

function ownerName(widgetId, entries) {
    if (!Array.isArray(entries)) return "";
    const owners = entries.filter(entry => entry && entry.widgetId === widgetId);
    if (owners.length !== 1) return "";
    return String(owners[0].humanDisplayName || owners[0].displayName || "").trim();
}

function displayName(route, entries) {
    const identity = routeIdentity(route);
    if (!identity) return "";
    const name=ownerName(identity.ownerId,entries);
    return name ? (identity.suffix ? name + " // " + identity.suffix : name) : "";
}

function installedIdentity(desktopId) {
    return normalizedDesktopId(desktopId) === "post-apollo-shelf"
        ? {ownerId:"shelf", oldSearchName:"Post Apollo Shelf", artwork:"../assets/shelf/shelf-s47.svg"} : null;
}

function installedDisplayName(desktopId, entries) {
    const identity=installedIdentity(desktopId);
    return identity ? ownerName(identity.ownerId,entries) : "";
}

function installedSearchAlias(desktopId) {
    return installedIdentity(desktopId)?.oldSearchName || "";
}

function launchDisplayName(source,route,entries,fallback) {
    if (!source || source._hiddenCommand) return fallback;
    return displayName(route,entries) || installedDisplayName(source.id,entries) || fallback;
}

// The desktop entry installed by Post Apollo itself is not a redirect;
// preserve its existing Exec/favorite identity while using its own artwork.
function installedArtwork(desktopId) {
    return installedIdentity(desktopId)?.artwork || "";
}
