import QtQuick

// A movable storage-shaped body with a captive pigtail. It is not a
// two-ended USB cord: only the actual USB-C tip can hold a connector claim.
MediaDeckApolloSongCord {
    id: storage
    property var registry: null
    readonly property string deviceId: cordId
    readonly property string connectorKind: "usb-c"
    layoutConnector: "usb-c-storage"
    layoutCatalogued: false
    policyRows: (registry?.rows ?? []).filter(row => row.kind === connectorKind)
    firstAccessibilityLabel: "Portable storage body (visual only)"
    secondAccessibilityLabel: "Captive USB-C storage plug (visual only)"
    retainedLeadLength: 74
    function canFit(head) { return !!head && head === secondId; }
    function contact(row) {
        return row?.kind === connectorKind ? Object.assign({},row,{insertionLip:row.seat,
            extraSeatedOverlap:.55 + (row.seatedBodyDepth ?? 0)}) : null;
    }
    portPolicy: ({
        row: key => storage.contact(storage.policyRows.find(row => row.key === key)),
        firstOpen: key => storage.policyRows.find(row => row.visible && row.key === key) ?? null,
        reserve: (key,head) => {}, // this device always starts loose
        owns: (key,head) => storage.canFit(head) && storage.registry?.claims?.[key] === head,
        seated: (key,head) => storage.canFit(head)
            ? storage.contact(storage.registry?.seated(key,storage.connectorKind,head)) : null,
        nearest: (point,head,limit) => storage.canFit(head)
            ? storage.contact(storage.registry?.nearest(point,storage.connectorKind,head,limit)) : null,
        commit: (key,head) => storage.canFit(head)
            ? storage.registry?.commit(key,storage.connectorKind,head) : "",
        busy: () => !!storage.registry?.activeHead,
        setActive: (head,active) => {
            const bank = storage.registry;
            if (bank && (active || bank.activeHead === head)) bank.activeHead = active ? head : "";
        },
        release: head => { if (storage.canFit(head)) storage.registry?.release(head); }
    })
    firstPlugArt: Component {
        Image {
            width: 27 * parent.connectorScale
            height: 62 * parent.connectorScale
            sourceSize: Qt.size(81,186)
            source: "../assets/icons/apollosong-captive-storage.svg"
        }
    }
    plugArt: Component {
        MediaDeckUsbCPlugHousing {
            scaleFactor: parent.connectorScale
            contacting: parent.pinSeated
        }
    }
}
