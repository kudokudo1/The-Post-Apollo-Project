.pragma library
.import "ConnectionsBrokerPolicy.js" as BrokerPolicy

// Developer-only prospective setup review. Not a route, provider enrollment,
// host probe, credential store, protocol negotiation or trust mechanism.
// The existing broker remains the sole authority and grants remain false.
var VERSION = 1;
var HOSTS = ["unselected","linux","truenas","windows","other"];
var PROTOCOLS = ["unselected","smb3","nfsv4-kerberos"];
var AUTHENTICATION = ["unselected","smb-authenticated-encrypted","kerberos-privacy"];
var SHARE_ROLE = ["unselected","dedicated-backup-replica"];
var DESTINATIONS = ["pc-local","apollo-nas"];

function exactKeys(value, keys) {
    return !!value && typeof value==="object" && !Array.isArray(value)
        && Object.keys(value).sort().join(",")===keys.slice().sort().join(",");
}

function review(value) {
    // Do not accept hostname, address, path, password, token, user name,
    // credentials, arbitrary mount options or a caller-supplied grant.
    var out={version:VERSION,kind:"NAS_SETUP_REVIEW_ONLY",status:"INVALID_SETUP_PLAN",
        missing:[],conflicts:[],ownerStatus:"NOT_REVIEWED",
        localNotesCanonical:true,appendOnlyReplica:true,canConnect:false,
        canEnroll:false,canReadReplica:false,canWriteReplica:false,
        credentialRelease:false,realOffsiteVerified:false};
    if (!exactKeys(value,["version","consumer","destinations","hostOS","hostNamed",
            "shareNamed","protocol","authentication","shareRole"])
        || value.version!==VERSION || value.consumer!=="notes"
        || !Array.isArray(value.destinations) || !value.destinations.length
        || value.destinations.length>DESTINATIONS.length
        || value.destinations.some(function(d){return typeof d!=="string"||DESTINATIONS.indexOf(d)<0;})
        || value.destinations.join(",")!==DESTINATIONS.filter(function(d){return value.destinations.indexOf(d)>=0;}).join(",")
        || HOSTS.indexOf(value.hostOS)<0 || PROTOCOLS.indexOf(value.protocol)<0
        || AUTHENTICATION.indexOf(value.authentication)<0 || SHARE_ROLE.indexOf(value.shareRole)<0
        || typeof value.hostNamed!=="boolean" || typeof value.shareNamed!=="boolean")return out;
    if (value.destinations.indexOf("apollo-nas")<0) {
        out.status="NAS_NOT_SELECTED";
        return out;
    }
    if (value.hostOS==="unselected")out.missing.push("NAS_OPERATING_SYSTEM");
    if (!value.hostNamed)out.missing.push("OPERATOR_SELECTED_NAS_DEVICE");
    if (!value.shareNamed)out.missing.push("DEDICATED_SHARE_NAME");
    if (value.protocol==="unselected")out.missing.push("STORAGE_PROTOCOL");
    if (value.authentication==="unselected")out.missing.push("AUTHENTICATED_TRANSPORT_PLAN");
    if (value.shareRole==="unselected")out.missing.push("DEDICATED_BACKUP_REPLICA_SCOPE");
    // Two recommended first deployments, not a universal NAS capability
    // catalog. NFS on other OSes needs specific review, not a silent fallback.
    if (value.protocol==="smb3"&&value.authentication!=="unselected"
            &&value.authentication!=="smb-authenticated-encrypted")
        out.conflicts.push("SMB3_REQUIRES_AUTHENTICATED_ENCRYPTION_PLAN");
    if (value.protocol==="nfsv4-kerberos") {
        if (value.hostOS!=="unselected"&&["linux","truenas"].indexOf(value.hostOS)<0)
            out.conflicts.push("NFSV4_HOST_REQUIRES_SEPARATE_REVIEW");
        if(value.authentication!=="unselected"&&value.authentication!=="kerberos-privacy")
            out.conflicts.push("NFSV4_REQUIRES_KERBEROS_PRIVACY_PLAN");
    }
    // Ask the actual existing owner contract, which is currently deny-only
    // and has no NAS provider. These are prospective request labels only;
    // never promote a known provider or even an allowed decision to a grant.
    var requirement=BrokerPolicy.requirement("apollo-nas");
    var decision=BrokerPolicy.decision({provider:"apollo-nas",consumer:"notes",
        operation:"backup.replica.readback"});
    out.ownerStatus=requirement.known===false&&decision.allowed===false&&decision.reason==="UNKNOWN_PROVIDER"
        ?"EXISTING_OWNER_HAS_NO_NAS_ADAPTER":"OWNER_CONTRACT_REVIEW_REQUIRED";
    out.status=out.conflicts.length?"SETUP_PLAN_CONFLICT"
        :out.missing.length?"SETUP_INFORMATION_REQUIRED"
        :out.ownerStatus==="EXISTING_OWNER_HAS_NO_NAS_ADAPTER"?"OWNER_ADAPTER_REQUIRED":"OWNER_CONTRACT_REVIEW_REQUIRED";
    return out;
}
