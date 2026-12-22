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
    allowManualPayout: false
    firstHeadWidth: 33
    property bool storageNoseExtended: true
    function canFit(head) { return !!head && head === secondId; }
    function contact(row) {
        return row?.kind === connectorKind ? Object.assign({},row,{insertionLip:row.seat,
            extraSeatedOverlap:.55 + (row.seatedBodyDepth ?? 0)}) : null;
    }
    paintOccluders: registry?.cordPaintOccluders ?? []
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
                    x: 8.5; y: storage.storageNoseExtended ? 46 : 34
                    width: 16; height: 15
                    radius: 1.6; border.color: "#51475b"
                    gradient: Gradient {
                        GradientStop { position: 0; color: "#7e7384" }
                        GradientStop { position: .52; color: "#e6e0ea" }
                        GradientStop { position: 1; color: "#9f95a6" }
                    }
                    Behavior on y { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
                    Rectangle { x: 3.1; y: 9.2; width: 3.25; height: 2.5; radius: .55; color: "#544960" }
                    Rectangle { x: 9.65; y: 9.2; width: 3.25; height: 2.5; radius: .55; color: "#544960" }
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
                        enabled: storage.cordsVisible && !storage.layoutRosterFrozen && !storage.captured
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
