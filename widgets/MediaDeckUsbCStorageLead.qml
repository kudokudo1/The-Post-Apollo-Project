import QtQuick

// A movable storage-shaped body with a captive pigtail. It is not a
// data bridge: the captive plug and extended drive nose share USB-C geometry
// and visual custody, without publishing a data-pair or filesystem grant.
MediaDeckApolloSongCord {
    id: storage
    property var registry: null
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
    firstPlugArt: Component {
        Item {
            id: loadedBody
            readonly property real artScale: parent?.connectorScale ?? 1
            Item {
                id: body
                width: storage.firstHeadWidth; height: storage.headLength
                transform: Scale { xScale: loadedBody.artScale; yScale: xScale }
                Rectangle {
                    id: slidingNose
                    objectName: "portableStorageNose"
                    // Use the same 64% width and 18.3% depth as the
                    // established 27x62 USB-C metal nose, not USB-A holes.
                    width: 27 * .64; height: storage.headLength * .183
                    x: (body.width-width)/2
                    y: storage.storageNoseExtended ? storage.headLength-height : 34
                    visible: !(loadedBody.parent?.pinSeated ?? false)
                    radius: Math.min(height/2, 2.9); border.color: "#51475b"
                    gradient: Gradient {
                        GradientStop { position: 0; color: "#7e7384" }
                        GradientStop { position: .52; color: "#e6e0ea" }
                        GradientStop { position: 1; color: "#9f95a6" }
                    }
                    Behavior on y { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
                }
                Image {
                    anchors.fill: parent
                    sourceSize: Qt.size(99,186)
                    source: "../assets/icons/apollosong-captive-storage.svg"
                }
                Rectangle {
                    id: band
                    objectName: "portableStorageSlider"
                    x: 5; y: storage.storageNoseExtended ? 31 : 22
                    width: 23; height: 8
                    radius: 1.5
                    color: slider.pressed ? "#a034a3" : slider.containsMouse ? "#765786" : "#4e3263"
                    border.color: slider.pressed ? "#f977eb" : "#8c6d9b"
                    Behavior on y { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
                    Repeater {
                        model: 3
                        Rectangle {
                            required property int index
                            x: 8.5 + index * 3; y: 1.6; width: .85; height: 4.5
                            radius: .4; color: "#be9ccb"
                        }
                    }
                    MouseArea {
                        id: slider
                        anchors.fill: parent
                        hoverEnabled: true
                        preventStealing: true
                        enabled: storage.cordsVisible && !storage.layoutRosterFrozen && !storage.captured && !storage.driveSeated
                        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                        property real originY: 0
                        onPressed:m=>originY=mapToItem(body,m.x,m.y).y
                        onReleased:m=>{
                            const delta=mapToItem(body,m.x,m.y).y-originY;
                            storage.storageNoseExtended=Math.abs(delta)<3
                                ? !storage.storageNoseExtended : delta>0;
                        }
                        Accessible.role: Accessible.Button
                        Accessible.name: storage.storageNoseExtended ? "Retract storage nose" : "Extend storage nose"
                        Accessible.onPressAction: if (enabled) storage.storageNoseExtended=!storage.storageNoseExtended
                    }
                }
            }
        }
    }
    plugArt: Component {
        MediaDeckUsbCPlugHousing {
            scaleFactor: parent.connectorScale
            contacting: parent.pinSeated
        }
    }
}
