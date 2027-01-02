import QtQuick
import "MediaDeckPortableOrientation.js" as Orientation

// Session inventory: one exact physical receipt per card, separately from
// temporary viewer grants and from the actual database owner. No file paths,
// database rows or authority travel in the visual receipt. Only an existing
// validated PX-5 volume can be reissued from an exact durable desktop pose.
QtObject {
    id: inventory
    property var slots: []
    property var activeCards: []
    property var returnedCards: []
    property var associations: ({})
    property var poses: ({})
    property int nextSerial: 1
    // A QObject reference survives the actual Quickshell Variants model
    // conversion. Plain JS objects are copied there; matching strings are
    // not a substitute for exact receipt identity.
    property Component receiptFactory: Component {
        QtObject {
            required property string serial
            required property var initialScreen
            required property point initialPosition
            readonly property string receiptId: serial
            readonly property var screen: initialScreen
            readonly property point position: initialPosition
        }
    }

    function exact(unit) {
        return !!unit && (activeCards.includes(unit) || returnedCards.includes(unit));
    }
    function active(unit) { return !!unit && activeCards.includes(unit); }
    function association(unit) {
        const receipt = exact(unit) ? associations[unit.receiptId] : null;
        if (receipt?.unit === unit) return receipt;
        // The volume manifest is the durable assignment. Its exact card is
        // recognizable even after the shell recreates session QObjects.
        const slot=exact(unit) ? slots.find(s=>s.volumeReceiptId && s.volumeReceiptId===unit.receiptId) : null;
        return slot ? Object.freeze({unit,storageKey:slot.storageKey,label:slot.storageLabel}) : null;
    }
    function poseFor(unit) {
        const pose=exact(unit) ? poses[unit.receiptId] : null;
        return pose?.unit===unit ? pose : {x:unit?.position?.x ?? 0,y:unit?.position?.y ?? 0,angle:0};
    }
    function park(unit,point,angle) {
        if (!active(unit) || !Number.isFinite(point?.x) || !Number.isFinite(point?.y)
                || !Number.isFinite(angle)) return false;
        poses=Object.assign({},poses,{[unit.receiptId]:Object.freeze({unit,x:point.x,y:point.y,angle})});
        return true;
    }
    function spawnPosition(screen,position) {
        // Do not put a second card underneath a currently visible one.
        // Use actual parked bounds and the real 60x76 SD body.
        const occupied=activeCards.filter(unit=>unit.screen===screen).map(unit=>{
            const p=poseFor(unit),b=Orientation.bounds(60,76,p.angle);
            return {left:p.x+b.left,top:p.y+b.top,right:p.x+b.right,bottom:p.y+b.bottom};
        });
        function free(x,y) {
            return !occupied.some(r=>x+64>r.left && x-4<r.right && y+80>r.top && y-4<r.bottom);
        }
        const x=Math.max(0,Math.min(screen.width-60,position.x));
        const y=Math.max(0,Math.min(screen.height-76,position.y));
        if(free(x,y)) return {x,y};
        for(let py=8;py<=screen.height-76;py+=84)
            for(let px=8;px<=screen.width-60;px+=68)
                if(free(px,py)) return {x:px,y:py};
        return null;
    }
    function summon(screen,position) {
        if (!screen || screen.width<60 || screen.height<76
                || !Number.isFinite(position?.x) || !Number.isFinite(position?.y)) return false;
        const landing=spawnPosition(screen,position);
        if(!landing) return false;
        // Reissue the same returned physical receipt on its own output.
        // No second identity is created while that card is back in stock.
        let unit=returnedCards.find(card=>card.screen===screen);
        const durable=slots.find(slot=>slot.screen===screen && slot.volumeReceiptId
            && !activeCards.some(card=>card.receiptId===slot.volumeReceiptId));
        if (durable) unit=returnedCards.find(card=>card.receiptId===durable.volumeReceiptId);
        if (unit) returnedCards=returnedCards.filter(card=>card!==unit);
        else if (durable) unit=receiptFactory.createObject(inventory,{
            serial:durable.volumeReceiptId,initialScreen:screen,
            initialPosition:Qt.point(landing.x,landing.y)});
        else unit=receiptFactory.createObject(inventory,{
            serial:"save-card:"+nextSerial++,initialScreen:screen,
            initialPosition:Qt.point(landing.x,landing.y)});
        if(!unit) return false;
        activeCards=[...activeCards,unit];
        park(unit,landing,0);
        return true;
    }
    function volumeIdentity(id) {
        return typeof id==="string" && /^save-card:volume:[0-9a-f]{32}$/.test(id)
            && slots.filter(slot=>slot.volumeReceiptId===id
                && slot.storageKey==="hi-fi:px5:storage" && !!slot.storageOwner
                && slot.allowedOperations?.includes("read") && slot.allowedOperations?.includes("write")).length===1;
    }
    // A desktop row is a location only, never a volume or storage grant.
    // It cannot create a receipt unless the actual validated owner manifest
    // currently supplies that exact volume identity.
    function restoreVolumePose(row,screen) {
        if (row?.type!=="save-card-volume" || !volumeIdentity(row.id)
                || !screen || screen.name!==row.output || row.ends?.length!==1
                || [...activeCards,...returnedCards].some(unit=>unit.receiptId===row.id)) return false;
        const end=row.ends[0], angle=end.angle;
        if (![end.x,end.y,angle].every(Number.isFinite) || end.x<0 || end.y<0
                || end.x>16384 || end.y>16384 || Math.abs(angle)>360) return false;
        const bounds=Orientation.bounds(60,76,angle);
        if (bounds.right-bounds.left>screen.width || bounds.bottom-bounds.top>screen.height) return false;
        const pose=Orientation.clampOrigin(Qt.point(end.x,end.y),60,76,angle,screen.width,screen.height);
        const unit=receiptFactory.createObject(inventory,{serial:row.id,initialScreen:screen,
            initialPosition:Qt.point(pose.x,pose.y)});
        if (!unit) return false;
        // Publish the pose before the Variants model can construct its card.
        poses=Object.assign({},poses,{[unit.receiptId]:Object.freeze({unit,x:pose.x,y:pose.y,angle})});
        activeCards=[...activeCards,unit];
        return true;
    }
    function returnCard(unit) {
        if (!active(unit)) return false;
        returnedCards=[...returnedCards,unit];
        activeCards=activeCards.filter(card=>card!==unit);
        return true;
    }
    function compatible(unit,slot) {
        if (!active(unit) || !slot?.visible || slot.screen!==unit.screen
                || typeof slot.storageKey!=="string" || !slot.storageKey
                || typeof slot.storageLabel!=="string" || !slot.storageLabel
                || !slot.storageOwner || !slot.allowedOperations?.includes("read")) return false;
        if (slot.volumeReceiptId && unit.receiptId!==slot.volumeReceiptId) return false;
        if (unit.receiptId.startsWith("save-card:volume:") && unit.receiptId!==slot.volumeReceiptId) return false;
        const assigned=association(unit);
        if (assigned && assigned.storageKey!==slot.storageKey) return false;
        // One logical device database per exact card, and one card per
        // device database. An unassigned blank cannot duplicate an owner.
        return !Object.values(associations).some(other=>
            other.storageKey===slot.storageKey && other.unit!==unit);
    }
    function slotFor(unit) {
        const candidates=slots.filter(slot=>compatible(unit,slot));
        // The current pilot has one actual slot. Multiple physical readers
        // will need explicit nearest-mouth selection, not a guessed grant.
        return candidates.length===1 ? candidates[0] : null;
    }
    function associate(unit,slot) {
        if (slotFor(unit)!==slot || !compatible(unit,slot)) return false;
        const previous=association(unit);
        if (previous) return previous.storageKey===slot.storageKey;
        associations=Object.assign({},associations,{[unit.receiptId]:Object.freeze({
            unit,storageKey:slot.storageKey,label:slot.storageLabel})});
        return true;
    }
}
