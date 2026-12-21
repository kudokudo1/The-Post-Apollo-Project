.pragma library

// The removable object's geometry is the painted front, not blank SVG
// insets, perspective extrusion, bay door, or host window dimensions.
var front = Object.freeze({x:17.25,y:16.25,width:225.5,height:132.5});
var nextId = 0;

function preview(folder, scale) {
    if (typeof folder !== "string" || !folder.startsWith("/") || folder === "/"
            || folder.length > 2000 || /[\x00-\x1f"\\]/.test(folder)
            || !Number.isFinite(scale) || scale <= 0) return null;
    return Object.freeze({id:"", folder:folder,
        label:folder.split("/").filter(part => part !== "").pop() || "Folder",
        palette:"apollo", scale:scale, width:front.width*scale, height:front.height*scale});
}

// Mint at the source only, never on drag, mount, or re-eject. This is session
// identity, not filesystem authorization; the actual bay still checks folder access.
function issue(folder, scale, folderIdentity = "", desktopFolderIdentity = "") {
    const seed = preview(folder,scale);
    if (!seed || (folderIdentity && !/^[0-9]+:[0-9]+$/.test(folderIdentity))) return null;
    if (desktopFolderIdentity && (!folderIdentity
            || !/^[0-9]+:[0-9]+:[0-9]+$/.test(desktopFolderIdentity)
            || !desktopFolderIdentity.startsWith(folderIdentity+":"))) return null;
    const identity={id:"cassette:"+(++nextId)};
    if (folderIdentity) identity.folderIdentity=folderIdentity;
    if (desktopFolderIdentity) identity.desktopFolderIdentity=desktopFolderIdentity;
    return Object.freeze(Object.assign({},seed,identity));
}

function valid(receipt) {
    return !!receipt && typeof receipt.id === "string" && /^cassette:[1-9]\d*$/.test(receipt.id)
        && Object.isFrozen(receipt) && typeof receipt.folder === "string"
        && typeof receipt.label === "string" && receipt.palette === "apollo"
        && (receipt.folderIdentity===undefined || /^[0-9]+:[0-9]+$/.test(receipt.folderIdentity))
        && (receipt.desktopFolderIdentity===undefined || (/^[0-9]+:[0-9]+:[0-9]+$/.test(receipt.desktopFolderIdentity)
            && !!receipt.folderIdentity && receipt.desktopFolderIdentity.startsWith(receipt.folderIdentity+":")))
        && Number.isFinite(receipt.scale) && receipt.scale > 0
        && receipt.width === front.width*receipt.scale && receipt.height === front.height*receipt.scale;
}
