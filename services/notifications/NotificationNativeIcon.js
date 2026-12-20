.pragma library

// Classifications keep their exact existing popup artwork selection.
function popupImage(website, image) {
    return String(website || "") === "" ? String(image || "") : "";
}

function allowedCapture(source) {
    const value = String(source || "");
    if (!value || value.length > 4096 || /[\u0000-\u001f]/.test(value))
        return false;
    return value.startsWith("image://qsimage/") || value.startsWith("image://icon//")
        || value.startsWith("/") || /^file:\/\/\//i.test(value) || /^qrc:\//i.test(value);
}

function thumbnail(value) {
    const text = String(value || "");
    return text.startsWith("iVBORw0KGgo") && text.length <= 13656
        && text.length % 4 === 0 && /^[A-Za-z0-9+/]+={0,2}$/.test(text) ? text : "";
}

function historyImage(website, image, nativeEventLive, archivedThumbnail) {
    const archived = thumbnail(archivedThumbnail);
    if (archived) return "data:image/png;base64," + archived;
    const source = popupImage(website, image);
    // Only refer to payload URLs while the original native event owns them.
    // Saved entries never use arbitrary paths/provider URLs to recover art.
    return nativeEventLive && allowedCapture(source) ? source : "";
}
