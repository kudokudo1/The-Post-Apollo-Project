.pragma library
// Existing Personal read preference summary only; never send or identity authority.
function fromReply(value) {
    if (!value || value.schema !== "post-apollo.phone.personal-remembered-read.v0"
            || value.execution !== "LOCAL_USER_PREFERENCE_NOT_AUTHORITY"
            || value.ownerKind !== "PERSONAL" || value.organizationAccess !== false
            || value.sendingEnabled !== false)
        return "UNKNOWN";
    if (value.state === "APPROVAL_REQUIRED" || value.state === "REVOKED")
        return "NONE";
    if (value.state !== "APPROVED" || typeof value.messagesAllowed !== "boolean"
            || typeof value.contactsAllowed !== "boolean")
        return "UNKNOWN";
    if (value.messagesAllowed && value.contactsAllowed) return "BOTH";
    if (value.messagesAllowed) return "MESSAGES";
    if (value.contactsAllowed) return "CONTACTS";
    return "UNKNOWN";
}
function allowed(mode, capability) {
    if (capability === "MESSAGES") return mode === "MESSAGES" || mode === "BOTH";
    if (capability === "CONTACTS") return mode === "CONTACTS" || mode === "BOTH";
    return false;
}
function toggle(mode, capability) {
    if (["NONE","MESSAGES","CONTACTS","BOTH"].indexOf(mode) < 0
            || ["MESSAGES","CONTACTS"].indexOf(capability) < 0)
        return "";
    const m = allowed(mode,"MESSAGES") !== (capability === "MESSAGES");
    const c = allowed(mode,"CONTACTS") !== (capability === "CONTACTS");
    return m ? (c ? "b" : "m") : (c ? "c" : "revoke");
}
// A Device button needs the exact current preference revision and paired profile.
function ticket(value) {
    const mode = fromReply(value);
    if (mode === "UNKNOWN" || !value || typeof value.profileId !== "string"
            || !/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/.test(value.profileId)
            || typeof value.contextKey !== "string"
            || !(value.contextKey === "none" && value.epoch === 0
                 || /^[A-Za-z0-9_-]{16,96}$/.test(value.contextKey) && Number.isInteger(value.epoch)
                    && value.epoch > 0 && value.epoch <= 2147483647))
        return null;
    return {mode:mode,profileId:value.profileId,contextKey:value.contextKey,epoch:value.epoch};
}
