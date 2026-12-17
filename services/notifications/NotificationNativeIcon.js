.pragma library

// Match the toast's existing nonwebsite native payload behavior.
function popupImage(website, image) {
    return String(website || "") === "" ? String(image || "") : "";
}

function historyImage(desktopEntry, website, image, nativeEventLive) {
    // The installed ChatGPT launcher is chatgpt.desktop. This structured
    // hint is display metadata, not proof of the sender's authority.
    const id = String(desktopEntry || "").toLowerCase();
    if (id !== "chatgpt" && id !== "chatgpt.desktop")
        return "";
    const source = popupImage(website, image);
    // Quickshell's icon provider returns a checkerboard on missing local
    // files, marked Ready. A file URL lets QML fall back on actual errors.
    const localIconPrefix = "image://icon//";
    if (source.startsWith(localIconPrefix))
        return "file:///" + source.slice(localIconPrefix.length);
    if (source.startsWith("/") || /^(file|qrc):/i.test(source))
        return source;
    // In-memory image URLs cannot be assumed to survive native event or
    // QuickShell restart. Only ask the provider while its owner is live.
    return nativeEventLive && source.startsWith("image://") ? source : "";
}
