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
function blueFerryProfileHint(source, appIcon, hints) {
    if (String(source||"").toLowerCase()!=="blueferry" || String(appIcon||"")!=="phone-symbolic") return "";
    const profile=(hints||{})["x-post-apollo-phone-profile-v1"];
    return typeof profile==="string" && /^[a-f0-9]{8}-[a-f0-9]{4}-4[a-f0-9]{3}-[89ab][a-f0-9]{3}-[a-f0-9]{12}$/.test(profile) ? profile : "";
}
function effectiveCategory(category,source,appIcon,actions) {
    const c=String(category||"generic").trim().toLowerCase();
    return c==="generic" && String(source||"").toLowerCase()==="blueferry"
        && isMessageDelivery(c,source,appIcon,actions) ? "im.received" : c;
}
// Old native history retained the message-presentation bit, not the action
// object. Only the exact legacy phone/message shape without an inline reply
// or group scope is eligible for presentation-only category recovery.
function historicalCategory(record) {
    const r=record||{}, c=String(r.category||"generic");
    return c==="generic" && String(r.source||"").toLowerCase()==="blueferry"
        && String(r.appIcon||"")==="phone-symbolic" && r.messagePresentation===true
        && r.inlineReplyOffered!==true && !r.groupMediaJson ? "im.received" : c;
}
function displaySource(source, deviceName) {
    if (String(source||"").toLowerCase()!=="blueferry") return String(source||"");
    const name=typeof deviceName==="string"?deviceName:"";
    return name && name.length<=56 && name===name.trim() && !/[\u0000-\u001f\u007f-\u009f]/.test(name) ? name : "Phone";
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
