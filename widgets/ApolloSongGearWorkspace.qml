import QtQuick
import Quickshell
import "ApolloSongGearCatalog.js" as Catalog

// Shell lifetime only. A widget emits create intent; it never owns gear.
Scope {
    id: workspace
    property var deck: null
    property bool observeHostUsbStorage: false
    property var hostUsbStorageOutput: null
    readonly property var hostStorageObserver: hostStorage
    readonly property var spawnedUsbWindows: spawnedStorage.instances
    readonly property var spawnedSerialCords: spawnedSerial.instances
    readonly property var portableUsbRows: hostStorage.rearRows.concat(spawnedUsbWindows.map(window=>window.rearPort).filter(row=>!!row))
    ApolloSongUsbStorageDesktop {
        id: hostStorage
        workingMode: workspace.workOn(workspace.hostUsbStorageOutput)
        observing: workspace.observeHostUsbStorage
        output: workspace.hostUsbStorageOutput
        registry: workspace.onDeckOutput(output) ? workspace.deck?.digitalCordRegistry ?? null : null
    }
    property var units: []
    property int nextSerial: 1
    property var pendingPose: null
    property var pendingCardReturn:null
    property bool loadedDesktopGear: false
    readonly property var parkedAntenna: desktop.rows.find(row=>row.type==="antenna") ?? null
    readonly property string desktopNotice: desktop.notice
    readonly property bool activeGearPlaced: units.some(unit=>!unit.desktopRow)
    function ownsDesktop(id) { return desktop.rows.some(row=>row.id===id); }
    ApolloSongDesktopGearStore {
        id: desktop
        Component.onCompleted: request("load")
        onCompleted: (packet,ok) => {
            const hand=workspace.pendingPose;
            workspace.pendingPose=null;
            const returning=workspace.pendingCardReturn;
            workspace.pendingCardReturn=null;
            if (ok && returning && packet.action==="resume" && packet.row.id===returning.receiptId)
                saveCards.returnCard(returning);
            if (packet.action==="load") workspace.loadedDesktopGear=true;
            if (!ok) { workspace.importDesktopRows(); return; }
            if (packet.action === "resume" && hand?.id === packet.row.id && hand.type !== "antenna")
                workspace.units=[...workspace.units.filter(unit=>unit.id!==hand.id),hand];
            workspace.importDesktopRows();
            if (hand?.type==="antenna" && packet.action==="resume")
                workspace.antennaResume(hand.ends[0],hand.screen);
        }
    }
    signal antennaResume(var pose, var screen)
    Connections {
        target: Quickshell
        function onScreensChanged() { workspace.importDesktopRows(); }
    }
    function importDesktopRows() {
        const active=units.filter(unit=>!unit.desktopRow && !desktop.rows.some(row=>row.id===unit.id));
        const parked=[];
        for (const row of desktop.rows) {
            if (row.type==="antenna" || row.type==="save-card-volume") continue;
            const serial=Number(row.id.split("-").pop());
            nextSerial=Math.max(nextSerial,serial+1);
            const outputs=Quickshell.screens.filter(screen=>screen.name===row.output);
            const entry=Catalog.get(row.type);
            if (outputs.length!==1 || !entry) continue;
            const screen=outputs[0];
            const ends=row.ends.map(p=>({x:Math.max(8,Math.min(screen.width-8,p.x)),
                y:Math.max(8,Math.min(screen.height-8,p.y)),angle:p.angle}));
            parked.push(Object.assign({},entry,{id:row.id,screen,position:Qt.point(ends[0].x,ends[0].y),
                layoutEnds:ends,desktopRow:row}));
        }
        units=[...active,...parked];
        importDesktopSaveCards();
    }
    function parkGear(unit, ends) {
        if (!unit || !ends || !unit.screen?.name || layoutRosterBusy) return false;
        return desktop.request("park",{id:unit.id,type:unit.type,output:unit.screen.name,ends},unit.desktopRow ?? null);
    }
    function workOn(screen) { return deck?.mediaWorkOn?.(screen) === true; }
    function inWorkArea(screen,pointer) {
        // An actual drag on the open Hi-Fi output is a pickup. It does not
        // have to land on the deck behind the Bottom-layer artwork.
        return workOn(screen) && !!pointer
            && pointer.x>=0 && pointer.y>=0 && pointer.x<screen.width && pointer.y<screen.height;
    }
    function dropDesktop(unit,ends,pointer,workAllowed=true) {
        if (!unit?.desktopRow || !ends || !pointer) return false;
        if (!workAllowed || !inWorkArea(unit.screen,pointer)) return parkGear(unit,ends);
        if (!desktop.request("resume",unit.desktopRow,unit.desktopRow)) return false;
        pendingPose=Object.assign({},unit,{desktopRow:null,desktopResumed:true,layoutEnds:ends,ends});
        return true;
    }
    function parkAntenna(screen,end) {
        if (!screen?.name || !end) return false;
        return desktop.request("park",{id:"px3-antenna",type:"antenna",output:screen.name,ends:[end]},parkedAntenna);
    }
    function dropAntenna(screen,end,pointer,workAllowed=true) {
        if (!parkedAntenna || !workAllowed || !inWorkArea(screen,pointer)) return parkAntenna(screen,end);
        if (!desktop.request("resume",parkedAntenna,parkedAntenna)) return false;
        pendingPose={id:"px3-antenna",type:"antenna",ends:[end],screen};
        return true;
    }
    property bool layoutRosterBusy: false
    property bool attachedRestoreSafe: false
    // USB factory visuals are passive only where the shell's external
    // widget adapters make no audio/data provision. No PX or app/capture jack.
    property var passiveDigitalPorts: ["social:usb-c","shelf:usb-c"]

    function attachedRosterAdmits(plan) {
        return !plan?.attached || attachedRestoreSafe;
    }
    function prepareAttached(cord, screen, keys) {
        if (!cord.ends.some(e => e.socket)) return [];
        if (!attachedRestoreSafe || !onDeckOutput(screen)) return null;
        const bank = cord.kind === "usb-c" ? deck?.digitalCordRegistry : deck?.patchRegistry;
        if (!bank) return null;
        const claims = [];
        for (const e of cord.ends) {
            if (!e.socket) continue;
            if (keys.has(e.socket)) return null;
            keys.add(e.socket);
            if (cord.kind === "usb-c") {
                const matches = bank.rows.filter(row => row.key === e.socket);
                const row = matches.length === 1 ? matches[0] : null;
                if (!row || row.kind !== "usb-c" || row.visible !== true
                        || !(row.layoutPassive === true || passiveDigitalPorts.includes(row.key))
                        || !row.seat || !Number.isFinite(row.seat.x) || !Number.isFinite(row.seat.y)
                        || row.seat.x < 0 || row.seat.y < 0 || row.seat.x >= screen.width || row.seat.y >= screen.height
                        || row.occupant || bank.claims[e.socket]) return null;
                claims.push({
                    commit: () => attachedRestoreSafe && bank.commit(e.socket,"usb-c",e.head) === e.socket,
                    undo: () => { if (bank.claims[e.socket] === e.head) bank.release(e.head); }
                });
            } else {
                const row = bank.current(e.socket);
                if (row?.layoutPassive !== true || row.visible !== true || row.occupant
                        || row.role !== "out" || row.speakerClear !== false || bank.reservedBy(e.socket)
                        || !row.jointPoint || !Number.isFinite(row.jointPoint.x) || !Number.isFinite(row.jointPoint.y)
                        || row.jointPoint.x < 0 || row.jointPoint.y < 0
                        || row.jointPoint.x >= screen.width || row.jointPoint.y >= screen.height
                        || !bank.available(row,e.head,"cable")) return null;
                claims.push({
                    commit: () => attachedRestoreSafe && bank.attach(e.head,e.socket,"cable"),
                    undo: () => { if (bank.reservedBy(e.socket) === e.head) bank.detach(e.head); }
                });
            }
        }
        return claims;
    }
    function beginLooseRoster(plan, screens) {
        if (!loadedDesktopGear || layoutRosterBusy || !attachedRosterAdmits(plan)) return null;
        const before = units;
        const serialBefore = nextSerial;
        const removed = new Set(plan.remove);
        if ([...removed].some(id => !before.some(unit => unit.id === id
            && !unit.desktopRow && ["analog","analog-mode","usb-c"].includes(unit.type)))) return null;
        const ids = new Set(before.map(unit => unit.id));
        const additions = [], reservations = [], keys = new Set();
        let serialAfter = nextSerial;
        for (const cord of plan.add) {
            const match = /^apollosong-gear-([1-9][0-9]{0,8})$/.exec(cord.id);
            const compatible = screens.filter(screen => plan.outputKey(screen) === cord.output);
            const kind = Catalog.get(cord.kind);
            if (!match || ids.has(cord.id) || !kind || !["analog","analog-mode","usb-c"].includes(kind.type)
                    || compatible.length !== 1 || !layoutParkFits(cord,compatible[0])) return null;
            const screen = compatible[0];
            const requests = prepareAttached(cord,screen,keys);
            if (!requests) return null;
            reservations.push(...requests);
            ids.add(cord.id);
            serialAfter = Math.max(serialAfter,Number(match[1])+1);
            additions.push(Object.assign({},kind,{id:cord.id,screen,
                position:cord.ends[0].socket ? Qt.point(0,0) : Qt.point(cord.ends[0].x,cord.ends[0].y),
                layoutEnds:cord.ends.map(e => e.socket ? {socket:e.socket} : {x:e.x,y:e.y,angle:e.angle}),layoutMode:cord.mode}));
        }
        layoutRosterBusy=true;
        const reserved=[];
        for (const entry of reservations) {
            if (!entry.commit()) {
                entry.undo();
                for (const done of reserved.reverse()) done.undo();
                layoutRosterBusy=false;
                return null;
            }
            reserved.push(entry);
        }
        units=[...before.filter(unit => !removed.has(unit.id)), ...additions];
        nextSerial=serialAfter;
        return {finish:ok => {
            if (!ok) {
                for (const entry of reserved.reverse()) entry.undo();
                workspace.units=before;
                workspace.nextSerial=serialBefore;
            }
            workspace.layoutRosterBusy=false;
        }};
    }
    function layoutParkFits(cord,screen) {
        const xOk = end => end.x >= 0 && end.x < screen.width;
        const yOk = end => end.y >= 0 && end.y < screen.height;
        return cord.ends.length === 2 && cord.ends.every(end => !!end.socket || xOk(end) && yOk(end));
    }
    function onDeckOutput(screen) {
        const target = deck?.screen;
        return !!screen && !!target && (screen === target
            || (!!screen.name && screen.name === target.name));
    }
    // Independent physical card receipts, not entries in the cord roster.
    readonly property alias saveCardInventory: saveCards
    readonly property var saveCardWindows: cardSurfaces.instances
    function desktopSaveCardRow(unit) {
        return desktop.rows.find(row=>row.type==="save-card-volume" && row.id===unit?.receiptId) ?? null;
    }
    function importDesktopSaveCards() {
        if (!loadedDesktopGear) return;
        for (const row of desktop.rows) {
            if (row.type!=="save-card-volume" || !saveCards.volumeIdentity(row.id)) continue;
            const outputs=Quickshell.screens.filter(screen=>screen.name===row.output);
            if (outputs.length===1) saveCards.restoreVolumePose(row,outputs[0]);
        }
    }
    function canSaveCard(card) {
        return loadedDesktopGear && !desktop.busy && !layoutRosterBusy && !card.visuallySeated
            && !card.cardGrip.pressed && !card.cardGrip.captureActive && saveCards.active(card.unit)
            && saveCards.volumeIdentity(card.unit.receiptId) && !!card.unit.screen?.name;
    }
    function parkSaveCard(card) {
        if (!canSaveCard(card)) return false;
        const unit=card.unit, pos=card.cardPosition, angle=card.cardAngle;
        return desktop.request("park",{id:unit.receiptId,type:"save-card-volume",output:unit.screen.name,
            ends:[{x:pos.x,y:pos.y,angle}]},desktopSaveCardRow(unit));
    }
    function returnSaveCard(unit) {
        if (!saveCards.active(unit)) return false;
        const row=desktopSaveCardRow(unit);
        if (!row) return saveCards.returnCard(unit);
        if (desktop.busy) return false;
        // Returning to stock explicitly retires the saved desktop pose.
        // Keep the exact card until the optimistic store acknowledges.
        if (!desktop.request("resume",row,row)) return false;
        pendingCardReturn=unit;
        return true;
    }
    ApolloSongSaveCardInventory {
        id: saveCards
        slots: workspace.deck?.saveCardVisualSocket ? [workspace.deck.saveCardVisualSocket] : []
        onSlotsChanged: workspace.importDesktopSaveCards()
    }
    function ownsSaveCard(unit) { return saveCards.active(unit); }
    function associateSaveCardStorage(unit,slot) { return saveCards.associate(unit,slot); }
    function summonSaveCard(screen, landing) {
        if (!screen || screen.width < 60 || screen.height < 76) return false;
        if (!loadedDesktopGear && saveCards.slots.some(slot=>slot.volumeReceiptId)) return false;
        const position=Catalog.anchoredOrigin(landing,screen.width,screen.height,
            saveCards.activeCards.filter(unit=>unit.screen===screen).map(unit=>unit.position))
            ?? {x:Math.max(0,Math.floor(screen.width/2-30)),y:Math.max(0,Math.floor(screen.height/2-38))};
        return saveCards.summon(screen,position);
    }
    function spawn(type, screen, landing) {
        if (!loadedDesktopGear || layoutRosterBusy || !screen || !Catalog.get(type)) return false;
        const onScreen = units.filter(unit => unit.screen === screen);
        const position = Catalog.anchoredOrigin(landing, screen.width, screen.height,
            onScreen.map(unit => unit.position)) ?? Catalog.origin(onScreen.length, screen.width, screen.height);
        const item = Catalog.allocate(type, nextSerial);
        if (!position || !item) return false;
        nextSerial++;
        units = [...units, Object.assign(item, {screen, position})];
        return true;
    }
    Variants {
        id: cardSurfaces
        model: saveCards.activeCards
        ApolloSongLooseSaveCard {
            id:cardSurface
            required property var modelData
            unit: modelData
            workingMode: workspace.workOn(modelData.screen)
            inventory: saveCards
            visualSocket: workspace.onDeckOutput(modelData.screen)
                ? saveCards.slotFor(modelData) : null
            desktopParked: !!workspace.desktopSaveCardRow(modelData)
            desktopSaveEnabled: workspace.canSaveCard(cardSurface)
            desktopSavePending: desktop.pending?.row?.id===modelData.receiptId
            onDesktopSaveRequested: workspace.parkSaveCard(cardSurface)
            onReturned: workspace.returnSaveCard(modelData)
        }
    }

    Variants {
        model: workspace.units.filter(unit => unit.type === "speaker")
        MediaDeckWidgetPatchBay {
            required property var modelData
            widgetId: modelData.id
            sourceScreen: modelData.screen
            hostVisible: true
            desktopParked: !!modelData.desktopRow
            desktopPark: pose=>workspace.parkGear(modelData,pose)
            desktopDrop: (pose,p,allowed)=>workspace.dropDesktop(modelData,pose,p,allowed)
            workspaceManaged: true
            workspaceWorking: workspace.workOn(modelData.screen)
            detachedAngle: modelData.layoutEnds?.[0]?.angle ?? 0
            face: Qt.rect(0, 0, 0, 0)
            detachedSpeaker: true
            detachedA: modelData.layoutEnds?.[0] ? Qt.point(modelData.layoutEnds[0].x,modelData.layoutEnds[0].y)
                : Qt.point(modelData.position.x + speakerWidth / 2,modelData.position.y + 7)
            deckWindow: workspace.deck
        }
    }
    Variants {
        model: workspace.units.filter(unit => unit.type === "microphone")
        MediaDeckWidgetPatchBay {
            required property var modelData
            widgetId: modelData.id
            sourceScreen: modelData.screen
            hostVisible: true
            desktopParked: !!modelData.desktopRow
            desktopPark: pose=>workspace.parkGear(modelData,pose)
            desktopDrop: (pose,p,allowed)=>workspace.dropDesktop(modelData,pose,p,allowed)
            workspaceManaged: true
            workspaceWorking: workspace.workOn(modelData.screen)
            detachedAngle: modelData.layoutEnds?.[0]?.angle ?? 0
            face: Qt.rect(0, 0, 0, 0)
            detachedMicrophone: true
            detachedA: modelData.layoutEnds?.[0] ? Qt.point(modelData.layoutEnds[0].x,modelData.layoutEnds[0].y)
                : Qt.point(modelData.position.x + speakerWidth / 2,modelData.position.y + 7)
            deckWindow: workspace.deck
        }
    }
    Variants {
        model: workspace.units.filter(unit => unit.head === "analog")
        MediaDeckApolloSongAnalog {
            required property var modelData
            layoutCanRestore: !modelData.desktopRow
            layoutRosterFrozen: workspace.layoutRosterBusy
            cordId: modelData.id
            desktopWorkLayer: !!modelData.desktopResumed
            desktopParked: !!modelData.desktopRow
            desktopPark: modelData.type === "usb-c-storage" ? null : pose=>workspace.parkGear(modelData,pose)
            desktopDrop: (pose,p,allowed)=>workspace.dropDesktop(modelData,pose,p,allowed)
            workspaceManaged: true
            workspaceWorking: workspace.workOn(modelData.screen)
            sourceScreen: modelData.screen
            hardwareScale: workspace.onDeckOutput(sourceScreen) ? workspace.deck.sharedJackScale : .8
            registry: !modelData.desktopRow && workspace.onDeckOutput(sourceScreen) ? workspace.deck.patchRegistry : null
            cordsVisible: workspaceLooseEligible || !!modelData.desktopRow || !!modelData.desktopResumed && workspace.workOn(sourceScreen)
                || workspace.deck?.cordsVisible !== false
            layoutHasInlineMode: modelData.inlineMode
            inlineSwitchEnabled: layoutHasInlineMode
            initialSocket: modelData.layoutEnds?.[0]?.socket ?? ""
            secondInitialSocket: modelData.layoutEnds?.[1]?.socket ?? ""
            initialA: modelData.layoutEnds?.[0]?.socket ? null : modelData.layoutEnds?.[0] ? Qt.point(modelData.layoutEnds[0].x,modelData.layoutEnds[0].y)
                : Qt.point(modelData.position.x + 12, modelData.position.y)
            initialB: modelData.layoutEnds?.[1]?.socket ? null : modelData.layoutEnds?.[1] ? Qt.point(modelData.layoutEnds[1].x,modelData.layoutEnds[1].y)
                : Qt.point(modelData.position.x + 72, modelData.position.y)
            firstLooseAngle: modelData.layoutEnds?.[0]?.angle ?? 0
            secondLooseAngle: modelData.layoutEnds?.[1]?.angle ?? 0
            channelMode: modelData.layoutMode ?? "stereo"
        }
    }
    Variants {
        model: workspace.units.filter(unit => unit.type === "usb-c")
        MediaDeckUsbCLead {
            required property var modelData
            layoutCanRestore: !modelData.desktopRow
            layoutRosterFrozen: workspace.layoutRosterBusy
            cordId: modelData.id
            desktopWorkLayer: !!modelData.desktopResumed
            desktopParked: !!modelData.desktopRow
            desktopPark: modelData.type === "usb-c-storage" ? null : pose=>workspace.parkGear(modelData,pose)
            desktopDrop: (pose,p,allowed)=>workspace.dropDesktop(modelData,pose,p,allowed)
            workspaceManaged: true
            workspaceWorking: workspace.workOn(modelData.screen)
            cordsVisible: workspaceLooseEligible || !!modelData.desktopRow || !!modelData.desktopResumed && workspace.workOn(sourceScreen)
                || workspace.deck?.cordsVisible !== false
            sourceScreen: modelData.screen
            hardwareScale: workspace.onDeckOutput(sourceScreen) ? workspace.deck.baseJackScale : .8
            registry: !modelData.desktopRow && workspace.onDeckOutput(sourceScreen) ? workspace.deck.digitalCordRegistry : null
            initialSocket: modelData.layoutEnds?.[0]?.socket ?? ""
            secondInitialSocket: modelData.layoutEnds?.[1]?.socket ?? ""
            initialA: modelData.layoutEnds?.[0]?.socket ? null : modelData.layoutEnds?.[0] ? Qt.point(modelData.layoutEnds[0].x,modelData.layoutEnds[0].y)
                : Qt.point(modelData.position.x + 12, modelData.position.y + 50)
            initialB: modelData.layoutEnds?.[1]?.socket ? null : modelData.layoutEnds?.[1] ? Qt.point(modelData.layoutEnds[1].x,modelData.layoutEnds[1].y)
                : Qt.point(modelData.position.x + 72, modelData.position.y + 50)
            firstLooseAngle: modelData.layoutEnds?.[0]?.angle ?? 180
            secondLooseAngle: modelData.layoutEnds?.[1]?.angle ?? 180
        }
    }
    Variants {
        id: spawnedStorage
        model: workspace.units.filter(unit => unit.type === "usb-c-storage")
        ApolloSongPortableUsbStorage {
            id: body
            required property var modelData
            // Factory storage has no observed backing device. It is the
            // same standalone front/rear plug body, not a captive lead.
            property QtObject bodyState: ApolloSongPortableUsbState {
                deviceId:body.modelData.id
                position:body.modelData.position
                output:body.modelData.screen
            }
            unit:bodyState
            workingMode:workspace.workOn(modelData.screen)
            registry:workspace.onDeckOutput(modelData.screen) ? workspace.deck?.digitalCordRegistry ?? null : null
        }
    }
    Variants {
        id:spawnedSerial
        model: workspace.units.filter(unit => unit.type === "usb-c-rs232")
        MediaDeckUsbSerialLead {
            required property var modelData
            cordId:modelData.id
            desktopWorkLayer:!!modelData.desktopResumed
            desktopParked:!!modelData.desktopRow
            desktopPark:pose=>workspace.parkGear(modelData,pose)
            desktopDrop:(pose,p,allowed)=>workspace.dropDesktop(modelData,pose,p,allowed)
            workspaceManaged:true
            workspaceWorking:workspace.workOn(modelData.screen)
            cordsVisible:workspaceLooseEligible || !!modelData.desktopRow
                || !!modelData.desktopResumed && workspace.workOn(sourceScreen)
                || workspace.deck?.cordsVisible !== false
            layoutRosterFrozen:workspace.layoutRosterBusy
            sourceScreen:modelData.screen
            // The adapter itself filters to visual-session-only rows.
            // Never supply a registry to saved desktop gear.
            visualRegistry:!modelData.desktopRow && workspace.onDeckOutput(sourceScreen)
                ? workspace.deck.digitalCordRegistry : null
            hardwareScale:workspace.onDeckOutput(sourceScreen) ? workspace.deck.baseJackScale : .8
            initialA:modelData.layoutEnds?.[0] ? Qt.point(modelData.layoutEnds[0].x,modelData.layoutEnds[0].y)
                : Qt.point(modelData.position.x+17,modelData.position.y+50)
            initialB:modelData.layoutEnds?.[1] ? Qt.point(modelData.layoutEnds[1].x,modelData.layoutEnds[1].y)
                : Qt.point(modelData.position.x+78,modelData.position.y+50)
            firstLooseAngle:modelData.layoutEnds?.[0]?.angle ?? 180
            secondLooseAngle:modelData.layoutEnds?.[1]?.angle ?? 180
        }
    }
    Variants {
        model: workspace.units.filter(unit => unit.type === "hdmi")
        MediaDeckHdmiLead {
            required property var modelData
            cordId: modelData.id
            desktopWorkLayer: !!modelData.desktopResumed
            desktopParked: !!modelData.desktopRow
            desktopPark: modelData.type === "usb-c-storage" ? null : pose=>workspace.parkGear(modelData,pose)
            desktopDrop: (pose,p,allowed)=>workspace.dropDesktop(modelData,pose,p,allowed)
            workspaceManaged: true
            workspaceWorking: workspace.workOn(modelData.screen)
            cordsVisible: workspaceLooseEligible || !!modelData.desktopRow || !!modelData.desktopResumed && workspace.workOn(sourceScreen)
                || workspace.deck?.cordsVisible !== false
            layoutRosterFrozen: workspace.layoutRosterBusy
            sourceScreen: modelData.screen
            hardwareScale: workspace.onDeckOutput(sourceScreen) ? workspace.deck.baseJackScale : .8
            registry: !modelData.desktopRow && workspace.onDeckOutput(sourceScreen) ? workspace.deck.digitalCordRegistry : null
            initialA: modelData.layoutEnds?.[0] ? Qt.point(modelData.layoutEnds[0].x,modelData.layoutEnds[0].y) : Qt.point(modelData.position.x + 17, modelData.position.y + 50)
            initialB: modelData.layoutEnds?.[1] ? Qt.point(modelData.layoutEnds[1].x,modelData.layoutEnds[1].y) : Qt.point(modelData.position.x + 73, modelData.position.y + 50)
            firstLooseAngle: modelData.layoutEnds?.[0]?.angle ?? 180
            secondLooseAngle: modelData.layoutEnds?.[1]?.angle ?? 180
        }
    }
    Variants {
        model: workspace.units.filter(unit => unit.type === "ethernet")
        MediaDeckEthernetLead {
            required property var modelData
            cordId: modelData.id
            desktopWorkLayer: !!modelData.desktopResumed
            desktopParked: !!modelData.desktopRow
            desktopPark: modelData.type === "usb-c-storage" ? null : pose=>workspace.parkGear(modelData,pose)
            desktopDrop: (pose,p,allowed)=>workspace.dropDesktop(modelData,pose,p,allowed)
            workspaceManaged: true
            workspaceWorking: workspace.workOn(modelData.screen)
            sourceScreen: modelData.screen
            hardwareScale: workspace.onDeckOutput(sourceScreen) ? workspace.deck.baseJackScale : .8
            registry: !modelData.desktopRow && workspace.onDeckOutput(sourceScreen) ? workspace.deck.digitalCordRegistry : null
            cordsVisible: workspaceLooseEligible || !!modelData.desktopRow || !!modelData.desktopResumed && workspace.workOn(sourceScreen)
                || workspace.deck?.cordsVisible !== false
            layoutRosterFrozen: workspace.layoutRosterBusy
            initialA: modelData.layoutEnds?.[0] ? Qt.point(modelData.layoutEnds[0].x,modelData.layoutEnds[0].y) : Qt.point(modelData.position.x + 17, modelData.position.y + 8)
            initialB: modelData.layoutEnds?.[1] ? Qt.point(modelData.layoutEnds[1].x,modelData.layoutEnds[1].y) : Qt.point(modelData.position.x + 73, modelData.position.y + 8)
            firstLooseAngle: modelData.layoutEnds?.[0]?.angle ?? 180
            secondLooseAngle: modelData.layoutEnds?.[1]?.angle ?? 180
        }
    }
    Variants {
        model: workspace.units.filter(unit => unit.head === "rca")
        MediaDeckRcaLead {
            required property var modelData
            cordId: modelData.id
            desktopWorkLayer: !!modelData.desktopResumed
            desktopParked: !!modelData.desktopRow
            desktopPark: modelData.type === "usb-c-storage" ? null : pose=>workspace.parkGear(modelData,pose)
            desktopDrop: (pose,p,allowed)=>workspace.dropDesktop(modelData,pose,p,allowed)
            workspaceManaged: true
            workspaceWorking: workspace.workOn(modelData.screen)
            channel: modelData.channel
            cordsVisible: workspaceLooseEligible || !!modelData.desktopRow || !!modelData.desktopResumed && workspace.workOn(sourceScreen)
                || workspace.deck?.cordsVisible !== false
            layoutRosterFrozen: workspace.layoutRosterBusy
            sourceScreen: modelData.screen
            hardwareScale: workspace.onDeckOutput(sourceScreen) ? workspace.deck.baseJackScale : .8
            registry: !modelData.desktopRow && workspace.onDeckOutput(sourceScreen) ? workspace.deck.digitalCordRegistry : null
            initialA: modelData.layoutEnds?.[0] ? Qt.point(modelData.layoutEnds[0].x,modelData.layoutEnds[0].y) : Qt.point(modelData.position.x + 17, modelData.position.y + 8)
            initialB: modelData.layoutEnds?.[1] ? Qt.point(modelData.layoutEnds[1].x,modelData.layoutEnds[1].y) : Qt.point(modelData.position.x + 73, modelData.position.y + 8)
            firstLooseAngle: modelData.layoutEnds?.[0]?.angle ?? 0
            secondLooseAngle: modelData.layoutEnds?.[1]?.angle ?? 0
        }
    }
}
