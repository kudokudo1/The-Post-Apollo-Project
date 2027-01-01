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
function choices(row, folder, options) {
    if (!options || options.blocked || !exactRow(row,folder)) return [];
    if (row.kind==="d"&&row.isDir) {
        return options.cassette ? [{id:"cassette",label:"SET OUT CASSETTE"}] : [];
    }
    if (row.kind!=="f"||row.isDir||!Number.isSafeInteger(row.sizeBytes)||row.sizeBytes<0||!row.modifiedExact) return [];
    const out=[];
    // Prefer the admitted typed carrier. The original passive file carrier
    // remains a deliberate alternate under the same key.
    if(options.cd)out.push({id:"cd",label:"SET OUT CD"});
    if(options.dvd)out.push({id:"dvd",label:"SET OUT DVD"});
    if(options.file)out.push({id:"file",label:"SET OUT FILE"});
    return out;
}
function ticket(row,folder,route) {
    return row&&route ? Object.freeze({row,folder,route:route.id}) : null;
}
function current(ticket, row, folder, routes, routeId) {
    return !!ticket && ticket.row===row && ticket.folder===folder
        && routes.some(route=>route.id===(routeId||ticket.route));
}
