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
function issue(folder, scale, folderIdentity = "", desktopFolderIdentity = "", labelSnapshot = null) {
    const seed = preview(folder,scale);
    if (!seed || (folderIdentity && !/^[0-9]+:[0-9]+$/.test(folderIdentity))) return null;
    if (desktopFolderIdentity && (!folderIdentity
            || !/^[0-9]+:[0-9]+:[0-9]+$/.test(desktopFolderIdentity)
            || !desktopFolderIdentity.startsWith(folderIdentity+":"))) return null;
    const identity={id:"cassette:"+(++nextId)};
    if (folderIdentity) identity.folderIdentity=folderIdentity;
    if (desktopFolderIdentity) identity.desktopFolderIdentity=desktopFolderIdentity;
    const label=verifiedLabelSnapshot(labelSnapshot,desktopFolderIdentity);
    if(label)identity.labelSnapshot=label;
    return Object.freeze(Object.assign({},seed,identity));
}

function valid(receipt) {
    return !!receipt && typeof receipt.id === "string" && /^cassette:[1-9]\d*$/.test(receipt.id)
        && Object.isFrozen(receipt) && typeof receipt.folder === "string"
        && typeof receipt.label === "string" && receipt.palette === "apollo"
        && (receipt.folderIdentity===undefined || /^[0-9]+:[0-9]+$/.test(receipt.folderIdentity))
        && (receipt.desktopFolderIdentity===undefined || (/^[0-9]+:[0-9]+:[0-9]+$/.test(receipt.desktopFolderIdentity)
            && !!receipt.folderIdentity && receipt.desktopFolderIdentity.startsWith(receipt.folderIdentity+":")))
        && (receipt.labelSnapshot===undefined || !!verifiedLabelSnapshot(receipt.labelSnapshot,receipt.desktopFolderIdentity))
        && Number.isFinite(receipt.scale) && receipt.scale > 0
        && receipt.width === front.width*receipt.scale && receipt.height === front.height*receipt.scale;
}

// Presentation-only snapshot, never an authority to access a folder. It is
// admitted only against the exact directory revision already verified at issue.
function verifiedLabelSnapshot(value,identity) {
    if(!value||typeof identity!=="string"||!/^[0-9]+:[0-9]+:[0-9]+$/.test(identity)
            ||value.identity!==identity)return null;
    const state=r=>r&&["ready","partial"].includes(r.state);
    const integer=n=>Number.isSafeInteger(n)&&n>=0;
    const allocation=state(value.allocation)&&integer(value.allocation.bytes)
        ?Object.freeze({state:value.allocation.state,bytes:value.allocation.bytes}):null;
    const contents=state(value.contents)&&integer(value.contents.items)&&integer(value.contents.folders)
        &&value.contents.folders<=value.contents.items
        ?Object.freeze({state:value.contents.state,items:value.contents.items,folders:value.contents.folders}):null;
    return allocation||contents?Object.freeze({identity,allocation,contents}):null;
}
function parentFolderName(folder) {
    // The receipt is a normalized actual source folder. Print only its immediate
    // original parent name, not a private absolute path or a guessed location.
    if(typeof folder!=="string"||!folder.startsWith("/")||folder==="/"||folder.endsWith("/")
            ||folder.includes("//")||/[\x00-\x1f]/.test(folder))return "";
    const parts=folder.split("/").slice(1);
    if(parts.some(part=>!part||part==="."||part===".."))return "";
    return parts.length>1?parts[parts.length-2]:"/";
}
function allocatedSizeLabel(receipt) {
    const measured=verifiedLabelSnapshot(receipt?.labelSnapshot,receipt?.desktopFolderIdentity)?.allocation;
    if(!measured)return "SIZE NOT MEASURED";
    const units=["B","KiB","MiB","GiB","TiB","PiB"];
    let i=0,n=measured.bytes;
    while(n>=1024&&i<units.length-1){n/=1024;i++;}
    return (measured.state==="partial"?"AT LEAST ":"")+(i===0?String(n):n.toFixed(n>=10?1:2))+" "+units[i]+" ON DISK";
}
function contentsLabel(receipt) {
    const measured=verifiedLabelSnapshot(receipt?.labelSnapshot,receipt?.desktopFolderIdentity)?.contents;
    if(!measured)return "CONTENTS NOT COUNTED";
    const prefix=measured.state==="partial"?"≥":"";
    return prefix+measured.items+(measured.items===1?" ITEM":" ITEMS")+" / "
        +prefix+measured.folders+(measured.folders===1?" FOLDER":" FOLDERS");
}
