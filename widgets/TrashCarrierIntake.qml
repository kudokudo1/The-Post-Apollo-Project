import QtQuick
import "CredenzaMediaSlotPolicy.js" as Slot
import "MediaDeckSourceReturnPolicy.js" as SourceReturn
import "../components/MediaCassettePhysical.js" as Cassette

// Physical Trash intake owns references, not filesystem trash/delete authority.
// A fresh read-only exact-source receipt precedes transfer of the loose token.
// Session references remain separate from GIO inventory and all Burn actions.
QtObject {
    id: intake
    property bool available: false
    property var port: null
    property var mediaDeck: null
    property var verify: null // explicit owner Process: request => started
    readonly property int capacity: 64
    property var entries: []
    property var preview: null
    property var pending: null
    property string notice: ""
    readonly property bool full: entries.length >= capacity
    onAvailableChanged: if (!available) preview=null
    onPortChanged: if (!port?.visible) preview=null

    function key(spec) { return spec ? spec.kind+":"+spec.identity : "" }
    function containsSpec(spec) {
        const exact=key(spec);
        return !!exact && (entries.some(packet=>key(packet.spec)===exact)
            || (pending?.mode==="admit" && key(pending.spec)===exact));
    }
    function containsPath(path) {
        return !!path && (entries.some(packet=>packet.spec.path===path)
            || (pending?.mode==="admit" && pending.spec.path===path));
    }
    function owns(packet) { return !!packet && entries.includes(packet) }
    function matchesSource(source,object,kind) {
        return !!source && !!object && source.parkedOutput===port?.screen
            && (kind==="tape" ? source.token===object && !source.turned : source.disc===object);
    }
    function canPlace(source,object,pose,kind) {
        if (!available || !port?.visible || !matchesSource(source,object,kind) || source.desktopSaveHeld) return false;
        if (kind==="tape") return Cassette.valid(object) && Slot.canReceive(port,pose,object.width);
        return Number.isFinite(pose?.width) && pose.width>=32 && Math.abs(pose.height-pose.width)<=.5
            && Math.abs((source.parkedRect?.width??0)-pose.width)<=.5
            && Slot.canReceive(port,pose,pose.width,true);
    }
    function specFor(object,kind) { return kind==="tape" ? SourceReturn.folderSpec(object) : SourceReturn.fileSpec(object) }
    function offer(source,object,pose,kind,release) {
        const spec=specFor(object,kind);
        const armed=preview?.source===source && preview?.object===object && preview?.kind===kind;
        const valid=!!spec && !pending && !full && !source?.sourceReturnPending
            && !source?.receiving && !containsSpec(spec) && canPlace(source,object,pose,kind);
        if (valid&&!release) preview={source,object,kind};
        else if (preview?.kind===kind && preview?.source===source) preview=null;
        if (!valid || (release&&!armed)) {
            if (object && canPlace(source,object,pose,kind))
                notice=full ? "CARRIER INTAKE FULL // EJECT OR RETURN AN ENTRY"
                    : !spec ? "NO VERIFIED FILESYSTEM SOURCE // CARRIER KEPT"
                    : containsSpec(spec) ? "CARRIER ALREADY IN TRASH INTAKE" : notice;
            return false;
        }
        if (!release) return true;
        const request=Object.freeze({mode:"admit",source,object,kind,spec,output:port.screen,
            point:port.point,diameter:kind==="cd"?pose.width:0});
        pending=request;
        source.sourceReturnPending=true;
        if (kind==="tape") source.receiving=true;
        notice="VERIFYING EXACT ORIGINAL // SOURCE UNCHANGED";
        if (verify?.(request)===true) return true;
        source.sourceReturnPending=false;
        if (kind==="tape") source.receiving=false;
        pending=null;notice="SOURCE CHECK UNAVAILABLE // CARRIER KEPT";
        return false;
    }
    function offerDisc(source,object,pose,release) { return offer(source,object,pose,"cd",release) }
    function offerTape(source,object,release) { return offer(source,object,source?.pose,"tape",release) }
    function requestReturn(packet) {
        if (!available || pending || !owns(packet)) return false;
        const request=Object.freeze({mode:"return",packet,spec:packet.spec});
        pending=request;notice="CHECKING ORIGINAL BEFORE RETURN";
        if (verify?.(request)===true) return true;
        pending=null;notice="SOURCE CHECK UNAVAILABLE // CARRIER KEPT";
        return false;
    }
    function complete(request,proof) {
        if (!request || pending!==request) return false;
        pending=null;
        if (request.mode==="return") {
            if (!available || !owns(request.packet) || !SourceReturn.matches(request.spec,proof)) {
                notice="ORIGINAL SOURCE CHANGED OR UNAVAILABLE // CARRIER KEPT";return false;
            }
            entries=entries.filter(packet=>packet!==request.packet);
            notice="RETURNED TO ORIGINAL FILESYSTEM // ORIGINAL UNCHANGED";
            return true;
        }
        const source=request.source;
        if (!source) {notice="SOURCE OWNER RETIRED // INTAKE REFUSED";return false;}
        const held=source.sourceReturnPending===true;
        source.sourceReturnPending=false;
        if (request.kind==="tape") source.receiving=false;
        const pose=request.kind==="tape" ? source.pose : source.parkedRect;
        const valid=held && !full && !containsSpec(request.spec) && available && port?.visible
            && request.output===port.screen && Math.hypot(port.point.x-request.point.x,port.point.y-request.point.y)<=2
            && canPlace(source,request.object,pose,request.kind) && SourceReturn.matches(request.spec,proof)
            && (request.kind==="tape" || Math.abs(pose.width-request.diameter)<=.5);
        if (!valid || !(request.kind==="tape" ? source.retire(request.object) : source.retireExact(request.object))) {
            notice="ORIGINAL OR SLOT CHANGED // CARRIER KEPT";return false;
        }
        const packet=Object.freeze({kind:request.kind,media:request.object,spec:request.spec,
            diameter:request.diameter,label:String(request.object.caption||request.object.name||request.object.label||"CARRIER")});
        entries=entries.concat([packet]);
        notice="CARRIER IN TRASH INTAKE // ORIGINAL UNCHANGED";
        return true;
    }
    function eject(packet) {
        if (!available || pending || !owns(packet)) return false;
        const width=packet.kind==="tape" ? packet.media.width : packet.diameter;
        const height=packet.kind==="tape" ? packet.media.height : packet.diameter;
        const position=Slot.ejectPosition(port,width,height);
        if (!position || !mediaDeck?.returnTrashCarrier(packet,port,position)) {
            notice="MAKE ROOM ABOVE TRASH TO EJECT // CARRIER KEPT";return false;
        }
        entries=entries.filter(item=>item!==packet);
        notice="CARRIER EJECTED // ORIGINAL UNCHANGED";
        return true;
    }
}
