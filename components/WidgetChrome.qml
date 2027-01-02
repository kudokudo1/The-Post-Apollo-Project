import QtQuick
import "../services/hologram/LoadoutCapture.js" as Loadout

// DW1: shared presentation and contextual menus, not a window or service owner.
// Consumers supply acknowledged state and handle requests in their own window.
Item {
    id: root
    // Heading typography only; never capture the heading string, custom
    // title contents, status/accessory data or any dynamic control state.
    FontInfo { id: loadoutHeadingFont; font: defaultHeading.font }
    function captureLoadoutHeading(){
        return {kind:root.titleComponent?"custom-omitted":"managed-default",
            color:Loadout.color(root.headingColor),dividerColor:Loadout.color(root.dividerColor),
            font:root.titleComponent?null:{family:String(defaultHeading.font.family),resolvedFamily:String(loadoutHeadingFont.family),
                pixelSize:defaultHeading.font.pixelSize,bold:defaultHeading.font.bold,italic:defaultHeading.font.italic}};
    }
    property color headingPunctuationGlowColor:"transparent"
    property var headingTextFormatter: null
    property bool interiorGlowEnabled: false
    objectName: "managedWidgetChrome"
    property Component bodyComponent
    property Item externalBody
    property color borderColor: Colors.cyan
    property string prismExplanation: ""
    property bool prismOpen: false
    // A widget can house its existing context surfaces in a separate piece
    // of its own chassis. Do not change their function or their owner.
    property Item contextualMenuHost: null
    property bool contextualBackOwnsClose: false
    property Item contextualControlsHost: null
    readonly property bool useLocalTrayTools: contextualControlsHost?.localPopupActions === true
    readonly property bool roundTrayActions: useLocalTrayTools && contextualControlsHost?.roundActionCaps === true
    readonly property bool trayUsesBeamContextTools: useLocalTrayTools && contextualControlsHost?.beamContextTools === true
    readonly property var contextualActionCaps: [soul, cube, prism]
    property bool trayRootSoulOpen: false
    readonly property bool contextualSoulOpen: useLocalTrayTools ? trayRootSoulOpen : soul.informationOpen
    function dismissContextSoul() {
        trayRootSoulOpen = false;
        soul.dismissInformation();
    }
    function trayToolAvailable(kind) {
        const page = contextualNavigationPage;
        return contextActive && contextualControlsFit && !contextualControlsHost?.scopeCovered
            && !!page?.visible && (page.trayActions ?? []).some(candidate => candidate.kind === kind);
    }
    function activateTrayTool(kind) {
        if (trayToolAvailable(kind)) contextualNavigationPage.trayInvokeKind(kind);
    }
    readonly property Item contextualNavigationPage: currentContextMenu?.trayActiveSurface ?? null
    function toggleContextSoul() {
        if (!contextActive || !contextualControlsHost || !soul.visible || (!useLocalTrayTools && !soul.available)) return false;
        if (useLocalTrayTools) {
            const next = !trayRootSoulOpen;
            prismOpen = false;
            tesseractOpen = false;
            trayRootSoulOpen = next;
            return true;
        }
        if (soul.pinned) {
            root.dismissContextSoul();
        } else {
            prismOpen = false;
            tesseractOpen = false;
            soul.pinInformation();
        }
        return true;
    }
    function openTrayTool(tool) {
        if (!contextActive || !contextualControlsHost || !contextualControlsFit) return;
        if (tool === "soul") {
            if (!contextualSoulOpen) toggleContextSoul();
            return;
        }
        if (tool !== "tesseract" && tool !== "prism") return;
        root.dismissContextSoul();
        tesseractOpen = tool === "tesseract";
        prismOpen = tool === "prism";
    }
    function closeContextMenus() {
        tesseractOpen = false;
        prismOpen = false;
        root.dismissContextSoul();
    }
    readonly property bool contextualMenuOpen: contextActive
        && (tesseractOpen || prismOpen || root.contextualSoulOpen)
    readonly property Item currentContextMenu: tesseractOpen ? tesseractPart.instance
        : prismOpen ? prismPart.instance : root.contextualSoulOpen ? soulPart.instance : null
    readonly property rect contextualMenuInputRect: currentContextMenu?.visible
        ? Qt.rect(currentContextMenu.x,currentContextMenu.y,currentContextMenu.width,currentContextMenu.height)
        : Qt.rect(0,0,0,0)
    property string widgetName: ""
    property string heading: widgetName + " //"
    property color headingColor: borderColor
    property color dividerColor: borderColor
    property color reloadColor: Colors.yellow
    property bool washSafePerimeter: false
    // Compatibility name: true now selects the standard action face;
    // false keeps the independently available legacy close recipe.
    property bool closeBlackBacking: true
    property var headerPlasticMaterial: null
    property bool headerPlasticKeepsGeometry: false
    property bool headerPlasticStateRimOnly: false
    readonly property bool enlargedPlasticKeys: !!headerPlasticMaterial && !headerPlasticKeepsGeometry
    property string closeAccessibleName: "Close " + widgetName
    property string reloadAccessibleName: "Reload " + widgetName
    property Component identityComponent
    // Optional replacement for the allocated heading, never another row.
    // The owner supplies artwork; a separately admitted shared grip may own it.
    property Component titleComponent
    property Component titleDragComponent
    property bool nativeTitleMoveSupported:false
    readonly property bool titleInteractionAvailable: contextActive && geometryReady
        && (nativeTitleMoveSupported||(positionSupported && positionAvailable && !positionLocked))
        && !tesseractOpen && !prismOpen && !root.contextualSoulOpen
        && (titleSlot.visible ? titleSlot.width > 0 : defaultHeading.visible && defaultHeading.width > 0)
        && (!responsiveHeader || (!!responsiveAllocation && responsiveAllocation.minimumFits))
    property Component extrasComponent
    property Item externalExtras
    // DW7d.3 opt-in: fixed controls first, title reserve, contextual pair,
    // then an optional elastic visual accessory. Defaults retain DW6 layout.
    property int headerTitleReserve: 0
    property Component headerAccessoryComponent
    property int headerAccessoryMinimum: 48
    property int headerAccessoryMaximum: 94
    readonly property bool responsiveHeader: headerTitleReserve > 0
    function allocateResponsiveHeader(available, gap, reserve, mandatoryWidths, contextWidths, accessoryMin, accessoryMax) {
        const cost = widths => widths.reduce((sum, width) => sum + width + gap, 0);
        const fixedCost = cost(mandatoryWidths);
        const minimumFits = available >= fixedCost + reserve;
        const contextCost = cost(contextWidths);
        const contextFit = minimumFits && available >= fixedCost + reserve + contextCost;
        const remainder = Math.max(0, available - fixedCost - (contextFit ? contextCost : 0));
        const candidate = Math.max(0, Math.min(accessoryMax, remainder - reserve - gap));
        const accessoryWidth = candidate > 0 && candidate >= accessoryMin ? candidate : 0;
        return { minimumFits: minimumFits, contextFit: contextFit,
            accessoryWidth: accessoryWidth,
            titleWidth: Math.max(0, remainder - (accessoryWidth > 0 ? accessoryWidth + gap : 0)) };
    }
    readonly property var responsiveAllocation: allocateResponsiveHeader(header.width, header.spacing, headerTitleReserve,
            (contextualControlsHost ? [close.width] : [cube.width, close.width]).concat(reload.visible ? [reload.width] : [],
                identitySlot.visible ? [identitySlot.width] : [],
                extrasSlot.visible ? [extrasSlot.width] : [],
                externalExtrasHost.visible ? [externalExtrasHost.width] : [],
                statusSlot.visible ? [statusSlot.width] : []),
            (contextualControlsHost ? [] : [soul.width, prism.width]), headerAccessoryMinimum,
            headerAccessoryComponent ? Math.max(0, headerAccessoryMaximum) : 0)
    readonly property bool headerMinimumFits: !responsiveHeader || (!!responsiveAllocation && responsiveAllocation.minimumFits)
    readonly property bool contextualControlsFit: !responsiveHeader || (!!responsiveAllocation && responsiveAllocation.contextFit)
    onContextualControlsFitChanged: if (!contextualControlsFit) {
        prismOpen = false;
        root.dismissContextSoul();
    }
    readonly property Item extrasItem: externalExtrasHost
    property string soulExplanation: ""
    property bool contextActive: visible
    property bool reloadSupported: false
    property bool reloadAvailable: true
    property bool reloadLoadingArtwork: false
    property string reloadLoadingPhase: "idle"
    property real reloadLoadingProgress: -1
    property bool geometryReady: true
    // DW7d: opt-in, owner-supplied read-only observation. Never owns IPC.
    property bool observationSupported: false
    property bool observationBusy: false
    // Existing observer status is presentation-only, never an admission guard.
    property string observationPhase: "idle"
    property string observationReadout: ""
    readonly property bool observationRequestAvailable: (tesseractPart.instance?.ownerControlsActive === true)
        && observationSupported && !observationBusy
    signal observationRequested()
    property bool dimensionLocked: false
    property bool positionLocked: false
    property bool lockSupported: false
    signal locksRequested(bool lockPosition, bool lockDimensions)
    property bool positionSupported: false
    property bool positionAvailable: false
    property bool positionCustom: false
    property string positionReadout: ""
    signal positionRequested(real horizontal, real vertical)
    property var positionSnapshot:null
    signal positionMoveRequested(var original,real x,real y)
    signal positionResetRequested()
    property var sizeOptions: [
        { id: "compact", label: "COMPACT" },
        { id: "expanded", label: "EXPANDED" },
        { id: "fullscreen", label: "FULL" }
    ]
    property string currentSize: "compact"
    property bool tesseractResizeParent: false
    property real tesseractResizeProgress: -1
    property var tesseractResizeStops: []
    signal resizeProgressRequested(int progress)
    property int inset: 12
    property bool specialistHeaderOrder: false
    property bool statusHeaderOrder: false
    property Component headerStatusComponent
    property int headerStatusWidth: 0
    property real reloadUnavailableOpacity: 0.34
    property int headerGap: 7
    property int headerTop: inset
    // Top edge of the visible cap, not the socket or glyph. A housing can
    // use this alignment without repositioning the shared close control.
    readonly property real closeCapTop: header.y + (topEdgeClose ? closeSlot.y : close.y)
        + (close.plasticFace ? close.plasticFaceTop : 0)
    readonly property Component closeTopOpenerArt: headerPlasticMaterial?.closeTopOpenerArt ?? null
    readonly property bool topEdgeClose: headerPlasticMaterial?.closeLegendOnChassis === true
    readonly property real closeTopOverhang: topEdgeClose ? Math.max(0,headerPlasticMaterial.closeTopOverhang ?? 0) : 0
    readonly property real closeTopShift: topEdgeClose ? -closeCapTop-closeTopOverhang : 0
    readonly property rect closeTopHit: Qt.rect(header.x+closeSlot.x, closeCapTop+closeTopShift,
        topEdgeClose && close.available ? close.width : 0, closeTopOverhang)
    readonly property Item closeTopHost: topEdgeClose ? headerPlasticMaterial.closeTopHost ?? null : null
    readonly property point closeTopHostPoint: closeTopHost
        ? Qt.point(headerPlasticMaterial.closeTopOrigin.x + closeTopHit.x,
            headerPlasticMaterial.closeTopOrigin.y + closeTopHit.y) : Qt.point(0,0)
    property int dividerTopGap: 6
    property int bodyGap: 10
    property int popupCompactTop: body.y
    property int popupExpandedTop: inset
    property Component dividerDecoration
    readonly property real bodyTop: body.y
    readonly property bool managementOpen: contextActive && tesseractOpen
    readonly property bool managementOwnerActive: (tesseractPart.instance?.ownerControlsActive === true)
    property bool tesseractOpen: false
    readonly property int sizeIndex: sizeOptions.findIndex(option => option.id === currentSize)
    readonly property Item bodyItem: body
    // DW4: owner-acknowledged preferences and storage status only.
    property bool lifecycleSupported: false
    property bool keepOpen: false
    property bool startupReopen: false
    property bool persistenceSupported: false
    property bool persistenceAvailable: false
    property bool persistenceDeferred: false
    property string persistenceReadout: ""
    signal lifecycleRequested(bool keep, bool reopen)
    signal geometrySaveRequested(bool replaceOtherOutput)
    signal closeRequested()
    signal closePointerPressDispatched()
    signal reloadRequested()
    signal sizeRequested(string level)

    clip: true
    function requestSize(level) {
        if (!contextActive || !geometryReady || dimensionLocked
                || !sizeOptions.some(option => option.id === level)) return false;
        sizeRequested(level);
        return true;
    }
    function requestResizeProgress(progress) {
        if (!contextActive || !geometryReady || dimensionLocked || !tesseractResizeParent
                || !Number.isInteger(progress) || progress < 0 || progress > 100
                || progress === tesseractResizeProgress) return false;
        resizeProgressRequested(progress);
        return true;
    }
    function nextResizeStop(delta, current, stops) {
        if (!delta || !Number.isInteger(current) || current < 0 || current > 100) return -1;
        let next = -1;
        for (const stop of stops) {
            const tick = stop ? stop.tick : -1;
            if (!Number.isInteger(tick) || tick < 0 || tick > 100) continue;
            if (delta > 0 ? tick > current && (next < 0 || tick < next)
                          : tick < current && (next < 0 || tick > next))
                next = tick;
        }
        return next;
    }
    function stepSize(delta) {
        if (tesseractResizeParent && tesseractResizeProgress !== -1)
            return requestResizeProgress(nextResizeStop(delta, tesseractResizeProgress, tesseractResizeStops));
        if (!delta || sizeIndex < 0) return false;
        const next = Math.max(0, Math.min(sizeOptions.length - 1,
                    sizeIndex + (delta > 0 ? 1 : -1)));
        return next !== sizeIndex && requestSize(sizeOptions[next].id);
    }
    function dismissMenus() {
        if (tesseractOpen) {
            if (!tesseractPart.instance?.closeDescendant()) tesseractOpen = false;
            return true;
        }
        if (prismOpen) {
            if (!prismPart.instance?.closePrismHelp()) prismOpen = false;
            return true;
        }
        if (root.contextualSoulOpen) {
            if (soulPart.instance?.closePrismHelp()) return true;
            root.dismissContextSoul();
            return true;
        }
        return false;
    }
    onContextActiveChanged: if (!contextActive) {
        tesseractOpen = false;
        prismOpen = false;
        root.dismissContextSoul();
    }

    // Private chrome; the frame owns its lifetime and the body component.
    data: [
        Row {
            id: header
            x: root.inset
            y: root.headerTop
            width: Math.max(0, root.width - 2 * root.inset)
            height: root.enlargedPlasticKeys ? 42 : 34
            spacing: root.headerGap
            Loader {
                id: identitySlot
                sourceComponent: root.identityComponent
                active: !!root.identityComponent
                visible: active && !!item
                width: item ? Math.max(0, item.implicitWidth) : 0
                height: header.height
            }
            WidgetHashText {
                id: defaultHeading
                ownerGlowActive: root.contextActive
                punctuationGlowColor:root.headingPunctuationGlowColor
                objectName: "managedDefaultHeading"
                visible: !titleSlot.visible
                width: root.responsiveHeader ? (root.responsiveAllocation ? root.responsiveAllocation.titleWidth : 0)
                    : Math.max(0, header.width - close.width
                    - (root.contextualControlsHost ? 0 : soul.width + prism.width + cube.width)
                    - (reload.visible ? reload.width + header.spacing : 0)
                    - (identitySlot.visible ? identitySlot.width + header.spacing : 0)
                    - (extrasSlot.visible ? extrasSlot.width + header.spacing : 0)
                    - (externalExtrasHost.visible ? externalExtrasHost.width + header.spacing : 0)
                    - (statusSlot.visible ? statusSlot.width + header.spacing : 0)
                    - header.spacing * (root.contextualControlsHost ? 1 : 4))
                height: header.height
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
                textFormat: root.headingTextFormatter ? Text.StyledText : Text.AutoText
                text: root.headingTextFormatter ? root.headingTextFormatter(root.heading) : root.heading
                color: root.headingColor
                font.pixelSize: 16
            }
            Loader {
                id: titleSlot
                objectName: "managedTitleSlot"
                sourceComponent: root.titleComponent
                active: !!root.titleComponent
                visible: active && status === Loader.Ready && !!item
                width: defaultHeading.width
                height: header.height
                clip: true
            }
            SoulButton {
                id: soul
                readonly property Item traySoulSeat: root.roundTrayActions
                    ? root.contextualControlsHost?.soulActionHost ?? null : null
                parent: traySoulSeat || root.contextualControlsHost || header
                anchors.centerIn: parent === traySoulSeat ? traySoulSeat : null
                interiorGlowEnabled: root.interiorGlowEnabled
                plasticMaterial: root.headerPlasticMaterial
                moldedStateRimOnly: root.headerPlasticStateRimOnly
                objectName: "managedHeaderSoul"
                visible: root.contextualControlsFit
                mediaRoundHardware: root.roundTrayActions
                width: traySoulSeat ? 29 : root.roundTrayActions ? 33 : root.enlargedPlasticKeys ? 42 : 32
                height: root.roundTrayActions ? width : root.enlargedPlasticKeys ? 40 : width
                contextId: root.widgetName
                readonly property bool rhythmCap: !!traySoulSeat && root.contextualControlsHost?.rhythmActive === true
                available: rhythmCap || (root.useLocalTrayTools ? root.trayToolAvailable("soul") : root.contextActive)
                informationEnabled: !root.useLocalTrayTools && !root.tesseractOpen && !root.prismOpen
                keyboardSelected: available && root.useLocalTrayTools
                    && root.contextualNavigationPage?.traySelectedAction?.kind === "soul"
                onLeftClicked: if (rhythmCap) root.contextualControlsHost.rhythmHit("Soul");
                    else if (root.useLocalTrayTools) root.activateTrayTool("soul")
                onBeforeInformationToggle: if (root.contextualControlsHost && !root.useLocalTrayTools) {
                    root.tesseractOpen = false;
                    root.prismOpen = false;
                }
            }
            PrismButton {
                id: prism
                parent: root.contextualControlsHost || header
                interiorGlowEnabled: root.interiorGlowEnabled
                plasticMaterial: root.headerPlasticMaterial
                moldedStateRimOnly: root.headerPlasticStateRimOnly
                objectName: "managedHeaderPrism"
                visible: root.contextualControlsFit && !root.trayUsesBeamContextTools
                circularMoldedFace: root.roundTrayActions
                matchMoldedHitShape: root.roundTrayActions
                shadeRoundMoldedFace: root.roundTrayActions
                roundMoldedRimGlow: root.roundTrayActions
                deepRoundMoldedSocket: root.roundTrayActions
                width: root.roundTrayActions ? 33 : root.enlargedPlasticKeys ? 42 : 34
                height: root.roundTrayActions ? width : root.enlargedPlasticKeys ? 40 : 32
                available: root.useLocalTrayTools ? !root.trayUsesBeamContextTools && root.trayToolAvailable("prism") : root.contextActive
                selected: !root.useLocalTrayTools && root.prismOpen
                onLeftClicked: {
                    if (root.useLocalTrayTools) { root.activateTrayTool("prism"); return; }
                    if (!root.contextActive || !root.contextualControlsFit) return;
                    const next = !root.prismOpen;
                    root.tesseractOpen = false;
                    root.dismissContextSoul();
                    root.prismOpen = next;
                }
            }
            Item {
                id: specialistCubeHost
                visible: !root.contextualControlsHost && root.specialistHeaderOrder && !root.statusHeaderOrder
                width: cube.width
                height: cube.height
            }
            Loader {
                id: extrasSlot
                sourceComponent: root.extrasComponent
                active: !!root.extrasComponent && !root.externalExtras
                visible: active && !!item
                width: item ? Math.max(0, item.implicitWidth) : 0
                height: header.height
            }
            Item {
                id: externalExtrasHost
                visible: !!root.externalExtras
                width: root.externalExtras ? Math.max(0, root.externalExtras.implicitWidth) : 0
                height: header.height
            }
            Loader {
                id: accessorySlot
                objectName: "managedHeaderAccessory"
                sourceComponent: root.headerAccessoryComponent
                active: root.responsiveHeader && !!root.headerAccessoryComponent
                    && !!root.responsiveAllocation && root.responsiveAllocation.accessoryWidth > 0
                visible: active && status === Loader.Ready && !!item
                width: root.responsiveHeader && root.responsiveAllocation ? root.responsiveAllocation.accessoryWidth : 0
                height: header.height
                clip: true
            }
            Item {
                id: statusCubeHost
                visible: !root.contextualControlsHost && root.statusHeaderOrder
                width: cube.width
                height: cube.height
            }
            ReloadButton {
                id: reload
                interiorGlowEnabled: root.interiorGlowEnabled
                plasticMaterial: root.headerPlasticMaterial
                moldedStateRimOnly: root.headerPlasticStateRimOnly
                width: root.enlargedPlasticKeys ? 42 : implicitWidth
                height: root.enlargedPlasticKeys ? 40 : implicitHeight
                objectName: "managedHeaderReload"
                semanticColor: root.reloadColor
                loadingArtworkEnabled: root.reloadLoadingArtwork
                loadingPhase: root.reloadLoadingPhase
                loadingProgress: root.reloadLoadingProgress
                unavailableOpacity: root.reloadLoadingArtwork && root.reloadLoadingPhase === "running" ? 1 : root.reloadUnavailableOpacity
                Accessible.name: root.reloadAccessibleName
                visible: root.reloadSupported
                available: root.contextActive && root.reloadSupported && root.reloadAvailable
                onReloadRequested: root.reloadRequested()
            }
            Loader {
                id: statusSlot
                objectName: "managedHeaderStatus"
                sourceComponent: root.headerStatusComponent
                active: !!root.headerStatusComponent && root.headerStatusWidth > 0
                visible: active && status === Loader.Ready && !!item
                width: root.headerStatusWidth
                height: header.height
                clip: true
            }
            Item {
                id: standardCubeHost
                visible: !root.contextualControlsHost && !root.specialistHeaderOrder && !root.statusHeaderOrder
                width: cube.width
                height: cube.height
            }
            ResizeCubeButton {
                id: cube
                interiorGlowEnabled: root.interiorGlowEnabled
                plasticMaterial: root.headerPlasticMaterial
                moldedStateRimOnly: root.headerPlasticStateRimOnly
                circularMoldedFace: root.roundTrayActions
                matchMoldedHitShape: root.roundTrayActions
                shadeRoundMoldedFace: root.roundTrayActions
                roundMoldedRimGlow: root.roundTrayActions
                deepRoundMoldedSocket: root.roundTrayActions
                width: root.roundTrayActions ? 33 : root.enlargedPlasticKeys ? 42 : implicitWidth
                height: root.roundTrayActions ? width : root.enlargedPlasticKeys ? 40 : width * 16 / 17
                parent: root.contextualControlsHost || (root.statusHeaderOrder ? statusCubeHost
                    : (root.specialistHeaderOrder ? specialistCubeHost : standardCubeHost))
                objectName: "managedHeaderCube"
                visible: !root.trayUsesBeamContextTools
                managementEnabled: !root.useLocalTrayTools
                onLeftClicked: if (root.useLocalTrayTools) root.activateTrayTool("tesseract")
                selected: !root.useLocalTrayTools && root.tesseractOpen
                available: root.useLocalTrayTools ? !root.trayUsesBeamContextTools && root.trayToolAvailable("tesseract") : root.contextActive
                onResizeStepRequested: delta => { if (!root.useLocalTrayTools) root.stepSize(delta); }
                onMenuRequested: if (root.contextActive) {
                    if (root.useLocalTrayTools) { root.activateTrayTool("tesseract"); return; }
                    root.dismissContextSoul();
                    root.prismOpen = false;
                    root.tesseractOpen = !root.tesseractOpen;
                }
            }
            Item {
                id: closeSlot
                visible: !!root.closeTopHost
                width: close.width
                height: close.height
            }
            CrossCloseButton {
                washSafePerimeter: root.washSafePerimeter || root.closeBlackBacking
                id: close
                opacity: root.closeTopOpenerArt ? 0 : 1
                parent: root.closeTopHost ?? header
                z: root.closeTopHost ? 21 : 0
                Binding { target: close; property: "x"; value: root.closeTopHostPoint.x; when: !!root.closeTopHost }
                Binding { target: close; property: "y"; value: root.closeTopHostPoint.y; when: !!root.closeTopHost }
                showLabel: !closeLegend.visible
                useStandardActionFace: root.closeBlackBacking
                interiorGlowEnabled: root.interiorGlowEnabled
                plasticMaterial: root.headerPlasticMaterial
                moldedStateRimOnly: root.headerPlasticStateRimOnly
                width: root.closeTopOpenerArt ? 42 : root.enlargedPlasticKeys ? 42 : implicitWidth
                height: root.closeTopOpenerArt ? root.closeTopOverhang : root.enlargedPlasticKeys ? 40 : width * 16 / 17
                objectName: "managedHeaderClose"
                Accessible.name: root.closeAccessibleName
                available: root.contextActive
                onPressStateChanged: pressed => { if (pressed) root.closePointerPressDispatched(); }
                onCloseRequested: root.closeRequested()
            }
        },
        Loader {
            parent: root.closeTopHost ?? root
            active: !!root.closeTopOpenerArt
            visible: active && close.visible
            z: root.headerPlasticMaterial?.closeTopArtZ ?? 0
            x: root.closeTopHostPoint.x
            y: root.closeTopHostPoint.y
            width: close.width
            height: close.height + 4
            readonly property Item action: close
            readonly property bool actionHovered: closeLegend.powerHovered
            readonly property bool actionPressed: closeLegend.powerPressed
            sourceComponent: root.closeTopOpenerArt
        },
        // Fixed artwork on the surrounding header, not on the moving key.
        Item {
            id: closeLegend
            objectName: "managedHeaderCloseLegend"
            visible: root.topEdgeClose
            x: header.x + closeSlot.x + (close.width-width)/2
            y: root.closeCapTop + root.closeTopShift + close.height + (root.closeTopOpenerArt ? 9 : 1)
            width: visible ? 23 : 0
            height: 22
            readonly property bool interactiveLegend: !!root.closeTopOpenerArt
                && root.headerPlasticMaterial?.closeTopPowerInk === true
            readonly property bool powerPressed: close.pressed || legendPointer.pressed
            readonly property bool powerHovered: close.hovered || legendPointer.containsMouse
            readonly property bool powerLit: root.headerPlasticMaterial?.closeTopPowerInk === true
                && close.available && (powerHovered || powerPressed)
            Accessible.ignored: true // The real Close control already owns keyboard/accessibility.
            component EngravedCross: GohuText {
                anchors.fill: parent
                text: close.label
                font.pixelSize: close.labelPixelSize
                textFormat: Text.PlainText
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                transform: Translate { y: close.labelCenterOffsetY }
            }
            EngravedCross {
                anchors.verticalCenterOffset: 1
                color: root.headerPlasticMaterial?.highlight ?? "transparent"
                opacity: .64
                topPadding: 2
            }
            EngravedCross {
                color: Qt.darker(root.headerPlasticMaterial?.recess ?? "#111018", 1.35)
                bottomPadding: 3
            }
            EngravedCross {
                visible: !closeLegend.powerLit
                color: Qt.lighter(root.headerPlasticMaterial?.recess ?? "#111018", 1.48)
            }
            // Paint a tiny glyph-shaped halo beneath the engraving so it
            // remains visible on the software as well as GPU renderer.
            Repeater {
                model: closeLegend.powerLit ? [
                    [-1.15,0,.36],[1.15,0,.36],[0,-1.15,.36],[0,1.15,.36],
                    [-1,-1,.24],[1,1,.24],[-1,1,.24],[1,-1,.24],
                    [-2,0,.13],[2,0,.13],[0,-2,.13],[0,2,.13]
                ] : []
                delegate: EngravedCross {
                    required property var modelData
                    anchors.leftMargin: modelData[0]
                    anchors.rightMargin: -modelData[0]
                    anchors.topMargin: modelData[1]
                    anchors.bottomMargin: -modelData[1]
                    color: Qt.alpha(Colors.red, modelData[2])
                }
            }
            EngravedCross {
                objectName: "managedHeaderClosePowerInk"
                visible: closeLegend.powerLit
                color: closeLegend.powerPressed ? Colors.black : Colors.red
            }
            MouseArea {
                id: legendPointer
                objectName: "managedHeaderCloseLegendPointer"
                anchors.fill: parent
                enabled: closeLegend.visible && closeLegend.interactiveLegend && close.available
                hoverEnabled: enabled
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton
                onPressed: root.closePointerPressDispatched()
                onClicked: close.closeRequested()
            }
        },
        Loader {
            id: titleDragLoader
            parent: titleSlot.visible ? titleSlot : defaultHeading
            anchors.fill: parent
            z: 8
            active: !!root.titleDragComponent
            sourceComponent: root.titleDragComponent
        },
        Rectangle {
            id: divider
            x: root.inset
            y: header.y + header.height + root.dividerTopGap
            width: header.width
            height: 1
            color: root.dividerColor
            Loader {
                objectName: "managedDividerDecoration"
                anchors.fill: parent
                active: !!root.dividerDecoration
                sourceComponent: root.dividerDecoration
            }
        },
        Item {
            id: body
            x: root.inset
            y: divider.y + divider.height + root.bodyGap
            width: header.width
            height: Math.max(0, root.height - y - root.inset)
            Loader { anchors.fill: parent; active: !root.externalBody; sourceComponent: root.bodyComponent }
        },
        DeferredWidgetPart {
            id: soulPart
            requested: root.contextActive && root.contextualSoulOpen
            SoulPopup {
                id: information
                parent: root.contextualMenuHost || root
                objectName: "managedSoulInformation"
                embeddedViewport: !!root.contextualMenuHost
                trayBackOwnsClose: embeddedViewport && root.contextualBackOwnsClose
                trayPhysicalManagement: root.useLocalTrayTools
                trayLocalScroller: informationScroll
                trayLocalTextSize: root.useLocalTrayTools
                traySoulContextEnabled: root.useLocalTrayTools
                trayHelpViewport: root.contextualMenuHost
                open: root.contextualSoulOpen
                contextActive: root.contextActive && !root.tesseractOpen
                title: "SOUL // " + root.widgetName
                width: root.contextualMenuHost ? root.contextualMenuHost.width
                    : Math.max(0, Math.min(310, root.width - 2 * root.inset))
                x: root.contextualMenuHost ? 0 : Math.max(0, root.width - width - root.inset)
                compactTop: root.contextualMenuHost ? 0 : root.popupCompactTop
                expandedTop: root.contextualMenuHost ? 0 : root.popupExpandedTop
                maximumHeight: root.contextualMenuHost?.height ?? root.height
                onCloseRequested: root.dismissContextSoul()
                Flickable {
                    id: informationScroll
                    width: parent.width
                    height: information.embeddedViewport
                        ? Math.max(0, information.height - information.headerHeight - information.bodyGap - 2 * information.inset)
                        : informationText.implicitHeight
                    contentWidth: width
                    contentHeight: informationText.implicitHeight
                    boundsBehavior: Flickable.StopAtBounds
                    flickableDirection: Flickable.VerticalFlick
                    interactive: information.embeddedViewport && contentHeight > height
                    clip: information.embeddedViewport
                    SoulPopupText {
                        id: informationText
                        width: parent.width
                        text: root.soulExplanation || "NO CONTEXT-SPECIFIC INFORMATION YET"
                        textFormat: Text.PlainText
                        wrapMode: Text.Wrap
                        color: Colors.white
                        font.pixelSize: information.trayLocalTextSize ? 11 + 2 * information.sizeLevel : 11
                    }
                }
            }
        },
        DeferredWidgetPart {
            id: prismPart
            requested: root.contextActive && root.prismOpen
            SoulPopup {
                id: prismInformation
                parent: root.contextualMenuHost || root
                objectName: "managedPrismInformation"
                embeddedViewport: !!root.contextualMenuHost
                traySoulContextEnabled: root.useLocalTrayTools
                trayHelpViewport: root.contextualMenuHost
                trayBackOwnsClose: embeddedViewport && root.contextualBackOwnsClose
                open: root.prismOpen
                contextActive: root.contextActive && root.contextualControlsFit
                title: "PRISM // " + root.widgetName
                prismContextSurface: true
                prismContextLabel: root.widgetName
                prismContextExplanation: root.prismExplanation
                width: root.contextualMenuHost ? root.contextualMenuHost.width
                    : Math.max(0, Math.min(310, root.width - 2 * root.inset))
                x: root.contextualMenuHost ? 0 : Math.max(0, root.width - width - root.inset)
                compactTop: root.contextualMenuHost ? 0 : root.popupCompactTop
                expandedTop: root.contextualMenuHost ? 0 : root.popupExpandedTop
                // The first Prism is itself the context reader. Its header
                // button opens a child rather than toggling this reader off.
                fullTop: compactTop
                y: compactTop
                maximumHeight: root.contextualMenuHost?.height ?? Math.max(0, root.height - compactTop)
                naturalHeight: 320
                minimumReadableHeight: Math.min(160, maximumHeight)
                onCloseRequested: root.prismOpen = false
            }
        },
        DeferredWidgetPart {
            id: tesseractPart
            requested: root.contextActive && root.tesseractOpen
            TesseractMenu {
                id: tesseract
                parent: root.contextualMenuHost || root
                embeddedViewport: !!root.contextualMenuHost
                trayBackOwnsClose: embeddedViewport && root.contextualBackOwnsClose
                trayPhysicalManagement: root.useLocalTrayTools
                trayHelpViewport: root.contextualMenuHost
                showUnsupportedOwnerControls: true
                resizeParent: root.tesseractResizeParent
                ownerResizeProgress: root.tesseractResizeProgress
                ownerResizeStops: root.tesseractResizeStops
                onResizeProgressRequested: progress => {
                    if (root.tesseractOpen) root.requestResizeProgress(progress);
                }
                open: root.tesseractOpen
                contextActive: root.contextActive
                widgetName: root.widgetName
                launchCenterX: root.contextualMenuHost ? root.contextualMenuHost.width / 2
                    : header.x + cube.parent.x + cube.x + cube.width / 2
                hostWidth: root.contextualMenuHost?.width ?? root.width
                hostHeight: root.contextualMenuHost?.height ?? root.height
                compactTop: root.contextualMenuHost ? 0 : root.popupCompactTop
                expandedTop: root.contextualMenuHost ? 0 : root.popupExpandedTop
                currentSize: root.currentSize
                sizeOptions: root.sizeOptions
                positionSupported: root.positionSupported
                positionAvailable: root.positionAvailable
                positionCustom: root.positionCustom
                positionReadout: root.positionReadout
                positionSnapshot:root.positionSnapshot
                onPositionMoveRequested:(original,x,y)=>{
                    if(ownerControlsActive&&root.positionSupported&&root.positionAvailable&&!root.positionLocked)
                        root.positionMoveRequested(original,x,y);
                }
                onPositionRequested: (horizontal, vertical) => {
                    if (ownerControlsActive && root.positionSupported && root.positionAvailable && !root.positionLocked)
                        root.positionRequested(horizontal, vertical);
                }
                onPositionResetRequested: {
                    if (ownerControlsActive && root.positionSupported && root.positionCustom && !root.positionLocked)
                        root.positionResetRequested();
                }
                lifecycleSupported: root.lifecycleSupported
                keepOpen: root.keepOpen
                startupReopen: root.startupReopen
                persistenceSupported: root.persistenceSupported
                persistenceAvailable: root.persistenceAvailable
                persistenceDeferred: root.persistenceDeferred
                persistenceReadout: root.persistenceReadout
                onLifecycleRequested: (keep, reopen) => {
                    if (ownerControlsActive && root.lifecycleSupported)
                        root.lifecycleRequested(keep, reopen);
                }
                onGeometrySaveRequested: replaceOtherOutput => {
                    if (ownerControlsActive && root.persistenceSupported && root.persistenceAvailable
                            && replaceOtherOutput === root.persistenceDeferred)
                        root.geometrySaveRequested(replaceOtherOutput);
                }
                ownerGeometryReady: root.geometryReady
                observationSupported: root.observationSupported
                observationBusy: root.observationBusy
                observationPhase: root.observationPhase
                observationReadout: root.observationReadout
                onObservationRequested: if (root.observationRequestAvailable)
                    root.observationRequested()
                dimensionLocked: root.dimensionLocked
                positionLocked: root.positionLocked
                lockSupported: root.lockSupported
                onLocksRequested: (lockPosition, lockDimensions) => {
                    if (ownerControlsActive && root.lockSupported)
                        root.locksRequested(lockPosition, lockDimensions);
                }
                onSizeRequested: level => root.requestSize(level)
                onCloseRequested: root.tesseractOpen = false
            }
        }
    ]
}
