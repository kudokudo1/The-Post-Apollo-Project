.pragma library

// Classifications keep their exact existing popup artwork selection.
function popupImage(website, image) {
    return String(website || "") === "" && allowedCapture(image) ? String(image || "") : "";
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

// Presentation-only, not reply or sender authority. BlueFerry's native
// message sink exposes the exact Open conversation action; other iPhone
// app notifications do not. Explicit message categories need no app list.
function isMessageDelivery(category,source,appIcon,actions){
    const c=String(category||"").toLowerCase();
    if(c==="im.received"||c==="message")return true;
    if(String(source||"").toLowerCase()!=="blueferry"||String(appIcon||"")!=="phone-symbolic")return false;
    for(const a of actions||[])if(a&&String(a.identifier||"")==="default"&&String(a.text||"")==="Open conversation")return true;
    return false;
}
function blueFerryContactAvatar(source,messageDelivery,hints,image){
    // Public BlueFerry message source supplies image-path only for a
    // uniquely matched contact photo. Never lookup a display name or
    // reinterpret arbitrary native message artwork as a sender avatar.
    return messageDelivery===true&&String(source||"").toLowerCase()==="blueferry"
        &&typeof (hints||{})["image-path"]==="string"
        &&allowedCapture((hints||{})["image-path"])&&allowedCapture(image);
}
function displaySource(source){
    // Current BlueFerry notification does not supply a verified device
    // label. Preserve its real source separately for policy/action keys.
    return String(source||"").toLowerCase()==="blueferry"?"Phone":String(source||"");
}

// A native notification can supply artwork without declaring whether it is
// an attachment, avatar, or video thumbnail. Display the exact admitted
// pixels as generic notification media, never infer a provider identity or
// recover a filename mentioned in the message text. A typed preview wins.
function bodyMedia(websiteHost,message,avatar,image,typedAttachment,typedVideo){
    const host=String(websiteHost||"").toLowerCase();
    return !avatar&&!typedAttachment&&!typedVideo&&(message===true||["youtube.com","www.youtube.com","m.youtube.com","youtu.be"].includes(host))&&allowedCapture(image);
}
function bodyMediaSource(provided,image,live,archivedThumbnail){
    if(provided!==true)return "";
    const archived=thumbnail(archivedThumbnail);
    return archived?"data:image/png;base64,"+archived:live&&allowedCapture(image)?String(image):"";
}
