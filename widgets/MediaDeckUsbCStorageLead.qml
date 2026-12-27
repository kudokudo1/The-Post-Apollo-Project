import QtQuick

// A movable storage-shaped body with a captive pigtail. It is not a
// data bridge: the captive plug and extended drive nose share USB-C geometry
// and visual custody, without publishing a data-pair or filesystem grant.
MediaDeckApolloSongCord {
    id: storage
    property var registry: null
    // A session-only rear socket may disappear while this storage pigtail
    // is seated. Its exact retirement event is not a temporary fixed-port
    // hide: park just the matching end at the former mouth, as USB-C does.
    Connections {
        target: storage.registry
        function onPortableVisualSocketRetired(key, head, seat, angle) {
            storage.endpointA?.retirePortableSocket(key,head,seat,angle);
            storage.endpointB?.retirePortableSocket(key,head,seat,angle);
        }
    }
    readonly property string deviceId: cordId
    readonly property string connectorKind: "usb-c"
    layoutConnector: "usb-c-storage"
    layoutCatalogued: false
    policyRows: (registry?.rows ?? []).filter(row => row.kind === connectorKind)
    firstAccessibilityLabel: "Retractable USB-C storage drive (visual only)"
    secondAccessibilityLabel: "Captive USB-C storage plug (visual only)"
    retainedLeadLength: 74
    allowManualPayout: false
    firstHeadWidth: 33
    property bool storageNoseExtended: true
    readonly property bool driveSeated: endpointA?.hasClaim === true
    // The retracted nose cannot approach or claim any socket. The captive
    // end remains independently usable and both share the typed USB-C bank.
    function canFit(head) { return !!head && (head === secondId || (head === firstId && storageNoseExtended)); }
    function contact(row, head) {
        return row?.kind === connectorKind ? Object.assign({},row,{insertionLip:row.seat,
            // The blue drive shell ends ten model pixels before its extended
            // tip: seat the shell shoulder flush with the same port mouth.
            extraSeatedOverlap: head === firstId ? 10 : .55}) : null;
    }
    paintOccluders: registry?.cordPaintOccluders ?? []
    shadowCasters: registry?.cordShadowCasters ?? []
    portPolicy: ({
        row: key => storage.contact(storage.policyRows.find(row => row.key === key), ""),
        firstOpen: key => storage.policyRows.find(row => row.visible && row.key === key) ?? null,
        reserve: (key,head) => {}, // this device always starts loose
        owns: (key,head) => storage.canFit(head) && storage.registry?.claims?.[key] === head,
        seated: (key,head) => storage.canFit(head)
            ? storage.contact(storage.registry?.seated(key,storage.connectorKind,head),head) : null,
        nearest: (point,head,limit) => storage.canFit(head)
            ? storage.contact(storage.registry?.nearest(point,storage.connectorKind,head,limit),head) : null,
        commit: (key,head) => storage.canFit(head)
            ? storage.registry?.commit(key,storage.connectorKind,head) : "",
        busy: () => !!storage.registry?.activeHead,
        setActive: (head,active) => {
            const bank = storage.registry;
            if (bank && (active || bank.activeHead === head)) bank.activeHead = active ? head : "";
        },
        release: head => { if (head === storage.firstId || head === storage.secondId) storage.registry?.release(head); }
    })
    function toggleDrive() {
        if (storage.cordsVisible && !storage.layoutRosterFrozen && !storage.captured && !storage.driveSeated)
            storage.storageNoseExtended=!storage.storageNoseExtended;
    }
    firstHeadClickAction: ()=>storage.toggleDrive()
    firstHeadMiddleAction: ()=>storage.toggleDrive()
    firstPlugArt: Component {
        MediaDeckUsbCStorageArt {
            scaleFactor: parent.connectorScale
            extended: storage.storageNoseExtended
            contacting: parent.pinSeated
            held: parent.gripPressed
            hovered: parent.gripHovered
        }
    }
    plugArt: Component {
        MediaDeckUsbCPlugHousing {
            scaleFactor: parent.connectorScale
            contacting: parent.pinSeated
        }
    }
}
