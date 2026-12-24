import QtQuick
import "MediaDeckTypedCordPolicy.js" as Policy

QtObject {
    id: bank
    // Physical visuals on this output only. The rows below still own all
    // connector claims and have no dependency on these paint occluders.
    property var cordPaintOccluders: []
    property var cordShadowCasters: []
    // Physical custody only. Consumers may authorize a scoped route from
    // an exact pair, never from a single fitted end.
    property var ethernetCables: ({})
    property int ethernetReceiptSerial: 0
    function publishEthernetPair(id,token,first,last) {
        if (!id || !token) return;
        const previous=ethernetCables[id];
        if (previous && previous.token!==token) return;
        if (!first || !last) {
            if (!previous) return;
            const next=Object.assign({},ethernetCables);
            delete next[id];
            ethernetCables=next;
            return;
        }
        if (previous?.first.socket===first.socket && previous?.first.head===first.head
                && previous?.last.socket===last.socket && previous?.last.head===last.head) return;
        ethernetCables=Object.assign({},ethernetCables,{
            [id]:Object.freeze({token,generation:++ethernetReceiptSerial,
                first:Object.freeze({socket:first.socket,head:first.head}),
                last:Object.freeze({socket:last.socket,head:last.head})})});
    }
    readonly property var committedEthernetPairs: {
        const result=[];
        for (const [id,pair] of Object.entries(ethernetCables)) {
            const a=pair.first,b=pair.last;
            if (!a.head || !b.head || a.head===b.head || a.socket===b.socket
                    || activeHead===a.head || activeHead===b.head) continue;
            const first=seated(a.socket,"ethernet",a.head);
            const last=seated(b.socket,"ethernet",b.head);
            if (first?.accepting===false || last?.accepting===false || !first || !last) continue;
            result.push(Object.freeze({id,generation:pair.generation,first:a,last:b}));
        }
        return Object.freeze(result);
    }
    // CPU++ is the host uplink endpoint. A loop between the two deck
    // instruments (or a cable to any other observer) grants nothing.
    readonly property bool hifiHostEthernetLinked: committedEthernetPairs.some(pair => {
        const a=pair.first.socket,b=pair.last.socket;
        return (a==="cpu-plus:ethernet" && (b==="tray:ethernet" || b==="optical:ethernet"))
            || (b==="cpu-plus:ethernet" && (a==="tray:ethernet" || a==="optical:ethernet"));
    })
    // Physical HDMI signal proof is independent of USB file-transfer tickets.
    property var hdmiCables: ({})
    function publishHdmiPair(id, token, first, last) {
        if (!id) return;
        const previous = hdmiCables[id];
        if (!first || !last) {
            if (previous?.token !== token) return;
            const next = Object.assign({},hdmiCables);
            delete next[id];
            hdmiCables = next;
            return;
        }
        if (previous?.token === token && previous.first.socket === first.socket
                && previous.last.socket === last.socket) return;
        hdmiCables = Object.assign({},hdmiCables,{[id]:{token,first,last}});
    }
    readonly property bool opticalHdmiLinked: {
        let found = 0;
        for (const pair of Object.values(hdmiCables)) {
            const source = pair.first.socket === "optical:hdmi" ? pair.first : pair.last;
            const target = source === pair.first ? pair.last : pair.first;
            const bottomInput=target.socket === "tray:hdmi";
            const topInput=target.socket === "tray:hdmi-top";
            if (source.socket !== "optical:hdmi" || (!bottomInput && !topInput)
                    || !source.head || !target.head || source.head === target.head
                    || activeHead === source.head || activeHead === target.head) continue;
            const tx = seated(source.socket,"hdmi",source.head);
            const rx = seated(target.socket,"hdmi",target.head);
            // The shared lead's direction guard already committed the fixed
            // PX-9 OUT. A neutral top fitting on the same two-ended lead is
            // therefore receiving; a top explicitly observed as OUT may not.
            if (tx?.role === "out" && !!rx && rx.accepting !== false
                    && (rx.role === "in" || (topInput && rx.role === ""))) found++;
        }
        return found === 1;
    }

    // Composite picture authority is deliberately distinct from HDMI and
    // USB-C file transport, and never grants audio or starts playback.
    property var compositeCables: ({})
    function publishCompositePair(id, token, first, last) {
        if (!id) return;
        const old = compositeCables[id];
        if (!first || !last) {
            if (old?.token !== token) return;
            const next = Object.assign({},compositeCables);
            delete next[id];
            compositeCables = next;
            return;
        }
        if (old?.token === token && old.first.socket === first.socket && old.last.socket === last.socket) return;
        compositeCables = Object.assign({},compositeCables,{[id]:{token,first,last}});
    }
    function exactCompositeLinked(source,target) {
        let found = 0;
        for (const pair of Object.values(compositeCables)) {
            const tx = pair.first.socket === source ? pair.first : pair.last;
            const rx = tx === pair.first ? pair.last : pair.first;
            if (tx.socket !== source || rx.socket !== target
                    || !tx.head || !rx.head || tx.head === rx.head
                    || activeHead === tx.head || activeHead === rx.head) continue;
            if (seated(tx.socket,"rca:video",tx.head)?.role === "out"
                    && seated(rx.socket,"rca:video",rx.head)?.role === "in") found++;
        }
        return found === 1;
    }
    readonly property bool weatherOpticalCompositeLinked:
        exactCompositeLinked("weather:out:rca:video","optical:rca:video")
    readonly property bool cameraTrayCompositeLinked:
        exactCompositeLinked("camera:rca:video","tray:rca:video")
    // This is only seat evidence. It cannot select an app, start audio,
    // change an output, or authorize an arbitrary patch across the deck.
    function opticalRcaChannels(prefix) {
        const result={};
        for (const channel of ["left","right"]) {
            const kind="rca:"+channel, source=prefix+kind, target="optical:"+kind;
            const valid=[];
            for (const [id,pair] of Object.entries(compositeCables)) {
                const tx=pair.first.socket===source ? pair.first : pair.last;
                const rx=tx===pair.first ? pair.last : pair.first;
                if (tx.socket!==source || rx.socket!==target || !tx.head || !rx.head || tx.head===rx.head
                        || activeHead===tx.head || activeHead===rx.head) continue;
                if (seated(source,kind,tx.head)?.role==="out" && seated(target,kind,rx.head)?.role==="in")
                    valid.push({channel,cable:id,source,target});
            }
            if (valid.length===1) result[channel]=valid[0];
        }
        return result;
    }
    readonly property var empressOpticalRcaChannels: opticalRcaChannels("app-control:empress-out:")
    readonly property var weatherOpticalRcaChannels: opticalRcaChannels("weather:out:")
    readonly property var opticalRcaAudioProgram: {
        const empress=empressOpticalRcaChannels, weather=weatherOpticalRcaChannels;
        const seats=Object.values(weather);
        // Never make an automatic priority choice or combine unrelated sources.
        if (!seats.length) return {kind:"empress",pairs:empress,serial:"",peer:""};
        if (Object.keys(empress).length) return null;
        const receipts=seats.map(seat=>rows.find(row=>row.key===seat.source));
        const serial=receipts[0]?.audioSourceSerial || "";
        const peer=receipts[0]?.audioSourcePeer || "";
        if (!serial || !peer || !receipts.every(row=>row?.audioSourceSerial===serial
                && row?.audioSourcePeer===peer)) return null;
        return {kind:"weather",pairs:weather,serial,peer};
    }
    property var dataCables: ({})
    property int dataSequence: 0
    function publishDataPair(id, token, a, b, headA, headB) {
        if (!id) return;
        const previous = dataCables[id];
        if (!a || !b || a === b) {
            if (previous?.token !== token) return;
            const next = Object.assign({},dataCables);
            delete next[id];
            dataCables = next;
            return;
        }
        if (previous?.token === token && previous.a === a && previous.b === b) return;
        dataCables = Object.assign({},dataCables,
            {[id]:{token, a, b, headA, headB, generation:++dataSequence}});
    }
    // These are logical readbacks from committed connector claims, not
    // permission to copy data or a hover/cable-art inference.
    function committedDataPairs(tx, rx, prefix = "") {
        const result = [];
        for (const [id, entry] of Object.entries(dataCables)) {
            const forward = entry.a === tx && entry.b === rx;
            const reverse = entry.b === tx && entry.a === rx;
            if ((!forward && !reverse) || !entry.headA || !entry.headB || entry.headA === entry.headB
                    || [entry.headA,entry.headB].includes(activeHead)) continue;
            const source = seated(tx, "usb-c", forward ? entry.headA : entry.headB);
            const destination = seated(rx, "usb-c", forward ? entry.headB : entry.headA);
            if (!source || !destination || source.dataRole !== "tx" || destination.dataRole !== "rx"
                    || !source.dataEpoch || !destination.dataEpoch) continue;
            const ticket=[id,entry.generation,source.dataEpoch,destination.dataEpoch];
            if (prefix) ticket.unshift(prefix);
            result.push(JSON.stringify(ticket));
        }
        return result;
    }
    readonly property var shelfOpticalPairs: {
        const result = [];
        for (const [id, entry] of Object.entries(dataCables)) {
            const source = entry.a === "shelf:usb-c" && entry.b === "optical:usb-c"
                ? seated(entry.a,"usb-c",entry.headA)
                : entry.b === "shelf:usb-c" && entry.a === "optical:usb-c"
                    ? seated(entry.b,"usb-c",entry.headB) : null;
            const destination = source && (entry.a === "optical:usb-c" ? seated(entry.a,"usb-c",entry.headA)
                : seated(entry.b,"usb-c",entry.headB));
            if (!source || !destination || [entry.headA,entry.headB].includes(activeHead)
                    || source.dataRole !== "tx" || destination.dataRole !== "rx"
                    || !source.dataEpoch || !destination.dataEpoch) continue;
            result.push(JSON.stringify([id,entry.generation,source.dataEpoch,destination.dataEpoch]));
        }
        return result;
    }
    readonly property string shelfOpticalLink: shelfOpticalPairs.length === 1 ? shelfOpticalPairs[0] : ""

    readonly property var trayOpticalPairs: committedDataPairs("tray:usb-c-out","optical:usb-c","tray-to-optical")
        .concat(committedDataPairs("tray:usb-c-out-bottom","optical:usb-c","tray-to-optical"))
    readonly property string trayOpticalLink: trayOpticalPairs.length === 1 ? trayOpticalPairs[0] : ""

    property var rows: []
    // Session-only portable socket owners are separate from fixed device
    // rows; they can follow a held head without feeding its own front query.
    property var portableVisualRows: []
    readonly property var allRows: rows.concat(portableVisualRows)
    property var portableVisualClaims: ({})
    signal portableVisualSocketRetired(string key, string head, point seat, real angle)
    function retirePortableVisualSocket(key, seat, angle) {
        const head=claims[key];
        if (!head || portableVisualClaims[key]!==head || !seat || !Number.isFinite(seat.x)
                || !Number.isFinite(seat.y) || !Number.isFinite(angle)) return false;
        const next=Object.assign({},claims); delete next[key]; claims=next;
        const proof=Object.assign({},portableVisualClaims); delete proof[key]; portableVisualClaims=proof;
        portableVisualSocketRetired(key,head,seat,angle);
        return true;
    }
    property var claims: ({})
    property string activeHead: ""
    // Only stock defaults reserve an endpoint while its provider is closed.
    function reserveStock(key, head, kind) {
        if (!key || claims[key] || !rows.some(p => p.key === key && p.kind === kind)) return;
        claims = Object.assign({}, claims, {[key]: head});
    }
    function seated(key, kind, head) {
        return claims[key] === head ? Policy.admitted(allRows, claims, key, kind, head) : null;
    }
    function nearest(p, kind, head, limit = 13) {
        return Policy.nearest(allRows, claims, p, kind, head, limit);
    }
    function commit(key, kind, head) {
        const socket = key ? Policy.admitted(allRows, claims, key, kind, head) : null;
        const next = Policy.unseat(claims, head);
        if (socket) next[socket.key] = head;
        const proof=Policy.unseat(portableVisualClaims,head);
        if (socket?.visualOnly===true && socket?.sessionOnly===true) proof[socket.key]=head;
        portableVisualClaims=proof;
        claims = next;
        return socket?.key ?? "";
    }
    function drop(p, kind, head) {
        return commit(nearest(p, kind, head)?.key ?? "", kind, head);
    }
    function release(head) {
        portableVisualClaims=Policy.unseat(portableVisualClaims,head);
        claims = Policy.unseat(claims, head);
    }
}
