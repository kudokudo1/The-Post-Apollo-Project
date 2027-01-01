.pragma library

// The UI selects one existing carrier route. The real CredenzaW owner
// still independently verifies identity, file metadata, byte admission,
// physical-slot availability and completion. A selection never copies files.
function exactRow(row, folder) {
    if (!row || row.isParent || typeof row.path !== "string" || !row.path.startsWith("/")) return false;
    const slash=row.path.lastIndexOf("/");
    if ((slash>0?row.path.slice(0,slash):"/")!==folder) return false;
    return Array.isArray(row.identity)&&row.identity.length===2
        && row.identity.every(part=>/^[0-9]+$/.test(part));
}
function route(row, folder, options) {
    if (!options || options.blocked || !exactRow(row,folder)) return null;
    if (row.kind==="d"&&row.isDir) {
        return options.cassette ? {id:"cassette",label:"SET OUT CASSETTE"} : null;
    }
    if (row.kind!=="f"||row.isDir||!Number.isSafeInteger(row.sizeBytes)||row.sizeBytes<0||!row.modifiedExact) return null;
    // Prefer the single admitted typed carrier, otherwise the ordinary
    // passive file route if admitted. No alternative or prompt is offered.
    if(options.cd)return {id:"cd",label:"SET OUT CD"};
    if(options.dvd)return {id:"dvd",label:"SET OUT DVD"};
    if(options.file)return {id:"file",label:"SET OUT FILE"};
    return null;
}
function ticket(row,folder,route) {
    return row&&route ? Object.freeze({row,folder,route:route.id}) : null;
}
function current(ticket, row, folder, route) {
    return !!ticket && ticket.row===row && ticket.folder===folder
        && !!route && route.id===ticket.route;
}
