import QtQuick
import QtQuick.Effects
import Quickshell
import "MediaDeckSelectCapPalette.js" as SelectCap
import "MediaDeckBackLegend.js" as BackLegend
import "MediaDeckAppSourceIcon.js" as AppSourceIcon
import "../components"

// Physical-style browser controls. Search entry and media actions live
// here, not as clickable overlays on the display or cassette bay.
Item {
    id: bay
    required property var deckHost
    required property var controller
    property var discovery: null
    // MPRIS transport and exact audio-stream ownership remain separate.
    // Only the existing source cap is active when browsing is unavailable.
    property var empressAdapter: null
    property var empressPicker: null
    readonly property bool empressMode: !discovery && deckHost.transportMode === "mpris" && !!empressAdapter
    readonly property bool browserActionsEnabled: enabled && !empressMode
    readonly property Item empressPlayerPickerAnchor: empressMode ? sourceKey : null
    readonly property var empressPlayer: empressMode ? empressAdapter.activePlayer : null
    readonly property var empressDesktopApps: empressMode ? [...DesktopEntries.applications.values] : []
    // Only the already selected MPRIS player can resolve its corresponding
    // installed desktop icon; never infer an app from the window/title text.
    readonly property url empressPlayerIcon:
        AppSourceIcon.resolve(empressPlayer,empressDesktopApps,name => Quickshell.iconPath(name,true))
    readonly property url empressGenericIcon: Quickshell.iconPath("applications-multimedia",true)
        || Quickshell.iconPath("applications-multimedia-symbolic",true)
    readonly property bool empressCanCycle: empressMode && empressAdapter.availablePlayers.length > 0
    readonly property bool empressCanOpenPicker: empressMode && !!empressPicker?.canOpenPlayerPicker
    property bool moldedKeys: false
    property color roundFaceCapColor: plasticMaterial.base
    property Component searchGlassTexture
    property int navigationOffset: 0
    // Optional lamp datum in this browser's coordinates. Standalone hosts
    // without view lamps retain the row-centered telescope.
    property real searchKeyCenterX: NaN
    // Optional upper row top, in browser coordinates, for the list-key column.
    property real listKeyBankTop: 0
    property real unavailableDecorationOpacity: 1.0
    property point arrowKeyDirection: Qt.point(0,0)
    property bool searchEnterDown: false
    property string searchEnterMode: ""

    // Seat the body shortcut under the lower-left of the grown A cap.
    // Its geometry is available even when the browser keys are disabled.
    property Item shortcutSelectFace: null
    readonly property rect soulShortcutSeat: {
        const a = shortcutSelectFace;
        if (!a) return Qt.rect(0,0,0,0);
        const size = 27, separation = 5;
        const sx = a.x;
        const sy = a.y + a.height + separation;
        return Qt.rect(navigationRig.x + faceControls.x + faceCluster.x + sx,
            navigationRig.y + faceControls.y + faceCluster.y + sy,size,size);
    }
    readonly property real searchControlsBottom: searchRow.y + searchRow.height
    readonly property bool searchPowered: browserActionsEnabled && (!discovery || discovery.canEdit)
    // Scope is the actual search operation, not whether its results happen to be cached.
    // Discovery's provider directory is filtered in memory; a selected provider is remote.
    // Saved library favorites are local but their existing search control remains disabled.
    readonly property bool localSearchScope: discovery ? discovery.directory === true
        : ["local-mpd", "library-favorites"].includes(deckHost.catalogSource)
    readonly property real decorationOpacity: browserActionsEnabled ? 1.0 : unavailableDecorationOpacity
    property alias queryText: searchInput.text
    readonly property Item searchFocusEditor: discovery ? discoveryInput : searchInput
    readonly property bool searchEditing: searchFocusEditor.activeFocus
    readonly property alias searchFocusRegion: queryBezel

    readonly property var plasticMaterial: deckHost.plasticMaterial || Colors.forestPlastic("post-apollo-black")

    readonly property int listKeyGap: 4
    readonly property bool showAddQueueKey: typeof deckHost.addHighlightedToQueue === "function"
    readonly property bool showRemoveListKey: typeof deckHost.removeHighlightedFromList === "function"

    // The stacked list keys share one molded silhouette, including the well and lighting.
    component RoundListKey: ActionButton {
        width: 22
        height: width
        idleFillColor: bay.roundFaceCapColor
        idleBorderColor: bay.plasticMaterial.edge
        plasticMaterial: bay.moldedKeys ? ({
            base: idleFillColor, edge: idleBorderColor,
            highlight: bay.plasticMaterial.highlight, recess: bay.plasticMaterial.recess
        }) : null
        circularMoldedFace: true
        shadeRoundMoldedFace: true
        roundMoldedRimGlow: true
        hideMoldedBottomShadow: true
        deepRoundMoldedSocket: true
        moldedSemanticPress: true
        raisedUnavailableMoldedCap: true
        moldedInkStates: bay.moldedKeys
        matchMoldedHitShape: true
        keepAvailableLabelInks: true
        contentGlowIdleOpacity: 0.61
        contentGlowHoverOpacity: 0.78
        // All three keys stay dim and inert when their current action is unavailable.
        hoverWhenUnavailable: false
        showLabel: false
    }

    // Both physical keys use the very same engraved four-pointed star.
    component FavoriteStar: MediaTransportGlyph {
        symbol: "four-point-star"
        ink: Colors.magenta
        engravedCut: bay.plasticMaterial.recess
        engravedLip: Qt.alpha(bay.plasticMaterial.highlight, 0.45)
        engravedDepth: 0.45
        engravedLeftDepth: 0.30
    }

    readonly property bool hasQueue: typeof deckHost.toggleDeckQueue === "function"
    readonly property bool weatherTune: !discovery && !!deckHost.weatherBrowserVisible
    readonly property bool queueMode: !discovery && !!deckHost.deckQueueOpen
    readonly property bool outputMode: !discovery && !!deckHost.hifiOutputOpen
    readonly property bool folderMode: !discovery && !!deckHost.libraryFoldersOpen
    readonly property var browserRows: discovery ? discovery.rows : outputMode ? (deckHost.hifiOutputRows || [])
        : queueMode ? (deckHost.deckQueueRows || [])
        : folderMode ? (deckHost.libraryFolderRows || [])
        : weatherTune ? (deckHost.weatherTuneRows || []) : deckHost.browseItems
    readonly property int browserIndex: discovery ? discovery.selectedIndex : outputMode ? (deckHost.hifiOutputIndex ?? -1)
        : queueMode ? (deckHost.deckQueueIndex ?? -1)
        : folderMode ? (deckHost.libraryFolderIndex ?? -1)
        : weatherTune ? (deckHost.weatherTuneIndex ?? -1) : deckHost.browseIndex
    function highlightBrowserRow(index) {
        if (discovery) return discovery.highlight(index);
        if (outputMode) return !!deckHost.highlightHifiOutput?.(index);
        if (queueMode) return !!deckHost.highlightDeckQueue?.(index);
        if (folderMode) return !!deckHost.highlightLibraryFolder?.(index);
        if (weatherTune) return !!deckHost.highlightWeatherStation?.(index);
        return deckHost.highlightRow(index);
    }
    readonly property bool localBrowser: !discovery && browserActionsEnabled && deckHost.transportMode === "mpd"
        && !deckHost.weatherBrowserVisible && !deckHost.deckQueueOpen
    readonly property bool combinedBrowserKeys: ["local-mpd", "radio-browser"].includes(deckHost.catalogSource)

    function canActivateFaceKey(letter) {
        if (discovery) return browserActionsEnabled && (letter === "B"
            || letter === "A" && discovery.canChoose
            || letter === "X" && discovery.officialUrl.length > 0
            || letter === "Y" && discovery.canSave);
        if (outputMode) return browserActionsEnabled && (letter === "B"
            || (letter === "A" || letter === "X") && !!deckHost.hifiOutputCanChoose);
        if (queueMode) return browserActionsEnabled && (letter === "B" || letter === "Y"
            || (letter === "X" && !!deckHost.canRemoveQueuedStation)
            || (letter === "A" && browserRows.length > 0 && typeof deckHost.highlightDeckQueue === "function"));
        if (folderMode) return browserActionsEnabled && (letter === "B"
            || ((letter === "A" || letter === "X") && browserRows.length > 0));
        if (weatherTune) return browserActionsEnabled && !!deckHost.weatherTuneTicket?.(letter);
        if (!localBrowser) return false;
        if (combinedBrowserKeys && letter === "A")
            return !!deckHost.highlightedLoadCandidate && !controller.busy && !deckHost.pendingLoadController;
        if (combinedBrowserKeys && letter === "X")
            return !!deckHost.highlightedItem?.ref && !controller.busy && !deckHost.pendingLoadController;
        switch (letter) {
        case "A": return !!deckHost.highlightedItem?.ref && !controller.busy;
        case "B": return deckHost.navigationZone > 0;
        case "X": return !!deckHost.browserLoadCandidate && !controller.busy && !deckHost.pendingLoadController;
        case "Y": return true;
        default: return false;
        }
    }

    function activateFaceKey(letter, weatherPressTicket) {
        if (!canActivateFaceKey(letter)) return false;
        if (discovery) {
            if (letter === "B") return discovery.back();
            if (letter === "X") return discovery.openOfficial();
            if (letter === "Y") return discovery.enqueue();
            return discovery.activate();
        }
        if (outputMode) {
            if (letter === "B") return deckHost.toggleHifiOutput();
            return deckHost.chooseHifiOutput(deckHost.hifiOutputHighlight);
        }
        if (queueMode) {
            if (letter === "B") deckHost.toggleDeckQueue();
            else if (letter === "Y") deckHost.deckQueueViewZone = (deckHost.deckQueueViewZone + 1) % 3;
            else if (letter === "A") highlightBrowserRow(Math.max(0, browserIndex));
            else if (letter === "X" && deckHost.canRemoveQueuedStation) deckHost.removeQueuedStation();
            return true;
        }
        if (folderMode) return letter === "B" ? deckHost.backLibraryFolder() : deckHost.openLibraryFolderRow();
        if (weatherTune) return deckHost.activateWeatherTune?.(letter,
            weatherPressTicket === undefined ? deckHost.weatherTuneTicket(letter) : weatherPressTicket) === true;
        if (combinedBrowserKeys && letter === "A") return deckHost.selectAndLoadHighlighted();
        if (combinedBrowserKeys && letter === "X") {
            deckHost.selectHighlighted();
            return true;
        }
        switch (letter) {
        case "A": deckHost.selectHighlighted(); break;
        case "B": deckHost.navigationZone--; break;
        case "X": deckHost.enterHighlighted(); break;
        case "Y": deckHost.navigationZone = (deckHost.navigationZone + 1) % 3; break;
        }
        return true;
    }

    Item {
        id: searchRow
        readonly property int flankOffset: 2
        // Translate the complete row, preserving field width and every gap.
        transform: Translate { x: 2 }
        objectName: "mediaDeckSearchRow"
        anchors {
            top: parent.top
            left: parent.left; leftMargin: -6
            right: parent.right; rightMargin: 6
        }
        height: 30

        ActionButton {
            idleFillColor: bay.plasticMaterial.base
            raisedUnavailableMoldedCap: true
            moldedInkStates: bay.moldedKeys
            plasticMaterial: bay.moldedKeys ? ({
                base: sourceKey.semanticHeld ? Colors.dark : idleFillColor, edge: idleBorderColor,
                highlight: bay.plasticMaterial.highlight, recess: bay.plasticMaterial.recess, deepIconCut: true
                }) : null
            idleBorderColor: bay.plasticMaterial.edge
            id: sourceKey
            objectName: "mediaDeckCatalogSourceKey"
            anchors {
                right: bay.hasQueue ? queueKey.left : parent.right
                verticalCenter: parent.verticalCenter
                rightMargin: bay.hasQueue ? 4 : -searchRow.flankOffset
            }
            width: searchKey.width
            height: searchKey.height
            readonly property string modeName: bay.discovery ? bay.discovery.sourceName : bay.empressMode ? String(bay.empressPlayer?.identity || "Empress") : bay.deckHost.catalogSource === "youtube" ? "YouTube"
                : bay.deckHost.catalogSource === "radio-browser" ? "Radio"
                : bay.deckHost.catalogSource === "favorites" ? "Favorites"
                : bay.deckHost.catalogSource === "library-favorites" ? "Library Favorites"
                : bay.deckHost.catalogSource === "weather-radio" ? "Weather" : "Library"
            readonly property bool favoriteMode: !bay.empressMode && (modeName === "Favorites" || modeName === "Library Favorites")
            readonly property bool libraryMode: !bay.empressMode && modeName === "Library"
            readonly property bool semanticMode: bay.empressMode || libraryMode || modeName === "YouTube" || modeName === "Weather" || favoriteMode
            readonly property bool semanticHeld: semanticMode && pressed
            readonly property color modeLight: bay.empressMode ? Colors.omnitrix : favoriteMode ? Colors.magenta
                : modeName === "YouTube" ? Colors.red : libraryMode ? accentColor : Colors.yellow
            moldedSemanticPress: semanticMode
            moldedStateGlowUsesConfiguredColors: semanticMode
            readonly property url heldIcon: libraryMode ? "../assets/icons/hifi-library-shelf-pressed.svg"
                : modeName === "YouTube" ? "../assets/icons/hifi-youtube-pressed.svg"
                : "../assets/icons/hifi-weather-sun-pressed.svg"
            readonly property url modeIcon: bay.empressMode ? bay.empressPlayerIcon : libraryMode ? "../assets/icons/hifi-library-shelf.svg"
                : modeName === "YouTube" ? "../assets/icons/hifi-youtube-red.svg"
                : modeName === "Weather" ? "../assets/icons/hifi-weather-sun.svg" : ""
            label: bay.discovery ? bay.discovery.sourceLabel : bay.empressMode
                ? (bay.empressPlayer ? modeName.slice(0, 2).toUpperCase() : "EMP") : modeName.charAt(0)
            labelPixelSize: bay.discovery || bay.empressMode ? 9 : 16
            showLabel: bay.empressMode ? empressArtwork.status !== Image.Ready && empressFallback.status !== Image.Ready
                : !favoriteMode && !String(modeIcon).length
            Accessible.role: Accessible.Button
            Accessible.name: modeName
            Accessible.description: bay.discovery ? "Cycle the " + bay.discovery.displayName + " source"
                : bay.empressMode ? "Cycle available media players. Right-click for exact player or audio-only selection."
                : "Cycle the Hi-Fi browser source"
            Binding {
                when: sourceKey.semanticMode
                sourceKey.idleContentGlowColor: sourceKey.modeLight
                sourceKey.hoverContentGlowColor: sourceKey.modeLight
                sourceKey.pressedContentGlowColor: sourceKey.modeLight
                sourceKey.selectedContentGlowColor: sourceKey.modeLight
                sourceKey.keyboardSelectedContentGlowColor: sourceKey.modeLight
                sourceKey.idleSoftGlowColor: sourceKey.modeLight
                sourceKey.hoverSoftGlowColor: sourceKey.modeLight
                sourceKey.pressedSoftGlowColor: sourceKey.modeLight
                sourceKey.selectedSoftGlowColor: sourceKey.modeLight
                sourceKey.keyboardSelectedSoftGlowColor: sourceKey.modeLight
            }
            Image {
                objectName: "mediaDeckCatalogSourceArtwork"
                anchors.centerIn: parent
                width: Math.max(0, Math.min(sourceKey.artworkFaceWidth, sourceKey.artworkFaceHeight) - 6)
                height: width
                source: bay.empressMode ? "" : sourceKey.semanticHeld ? sourceKey.heldIcon : sourceKey.modeIcon
                sourceSize: Qt.size(96,96)
                fillMode: Image.PreserveAspectFit
                visible: !bay.empressMode && !sourceKey.favoriteMode && !sourceKey.showLabel
                opacity: sourceKey.available ? 1 : 0.38
            }
            // Keep the exact installed app emblem in its own authored colors;
            // the existing source cap owns the semantic glow and press state.
            Image {
                id: empressArtwork
                objectName: "mediaDeckEmpressSourceArtwork"
                anchors.centerIn: parent
                width: Math.max(0, Math.min(sourceKey.artworkFaceWidth, sourceKey.artworkFaceHeight) - 6)
                height: width
                source: bay.empressMode ? bay.empressPlayerIcon : ""
                sourceSize: Qt.size(96,96)
                fillMode: Image.PreserveAspectFit
                visible: bay.empressMode && status === Image.Ready
                opacity: sourceKey.available ? 1 : 0.38
            }
            Image {
                id: empressFallback
                objectName: "mediaDeckEmpressSourceFallback"
                anchors.centerIn: parent
                width: empressArtwork.width; height: width
                source: bay.empressMode && (!String(bay.empressPlayerIcon).length
                    || empressArtwork.status === Image.Error) ? bay.empressGenericIcon : ""
                sourceSize: Qt.size(96,96)
                fillMode: Image.PreserveAspectFit
                visible: bay.empressMode && empressArtwork.status !== Image.Ready && status === Image.Ready
                opacity: sourceKey.available ? 1 : 0.38
            }

            FavoriteStar {
                objectName: "mediaDeckFavoriteModeArtwork"
                anchors.centerIn: parent
                width: Math.max(0, Math.min(sourceKey.artworkFaceWidth, sourceKey.artworkFaceHeight) - 6)
                height: width
                visible: sourceKey.favoriteMode
                ink: sourceKey.semanticHeld ? Colors.dark : Colors.magenta
                opacity: sourceKey.available ? 1 : 0.38
            }
            available: bay.empressMode ? bay.empressCanCycle || bay.empressCanOpenPicker
                : !bay.outputMode && (!bay.moldedKeys || bay.browserActionsEnabled)
            // An ordinary action cap: the catalog and MPRIS never share a selection.
            onTriggered: {
                if (bay.empressMode) {
                    if (bay.empressCanCycle) bay.empressAdapter.selectNextPlayer();
                } else if (bay.discovery) bay.discovery.cycle();
                else bay.deckHost.toggleCatalogSource();
            }
            onRightClicked: {
                if (bay.empressCanOpenPicker) bay.empressPicker.togglePlayerPicker();
            }
        }


        ActionButton {
            id: queueKey
            objectName: "mediaDeckQueueKey"
            anchors { right: spareKey.left; rightMargin: 4; verticalCenter: parent.verticalCenter }
            width: sourceKey.width
            height: sourceKey.height
            visible: bay.hasQueue
            available: !bay.discovery && bay.hasQueue && bay.browserActionsEnabled && !bay.outputMode && !bay.deckHost.weatherBrowserVisible
                && bay.deckHost.transportMode === "mpd"
            idleFillColor: bay.plasticMaterial.base
            idleBorderColor: bay.plasticMaterial.edge
            raisedUnavailableMoldedCap: true
            moldedInkStates: bay.moldedKeys
            plasticMaterial: bay.moldedKeys ? ({
                base: idleFillColor, edge: idleBorderColor,
                highlight: bay.plasticMaterial.highlight, recess: bay.plasticMaterial.recess,
                deepIconCut: true
            }) : null
            selected: !!bay.deckHost.deckQueueOpen
            showLabel: false
            Accessible.role: Accessible.Button
            Accessible.name: (selected ? "Close " : "Open ")
                + (bay.deckHost.splitRadioView ? "station queue" : "music queue")
            onTriggered: bay.deckHost.toggleDeckQueue()
            Image {
                anchors.centerIn: parent
                width: Math.max(0, Math.min(queueKey.artworkFaceWidth, queueKey.artworkFaceHeight) - 6)
                height: width
                source: "../assets/icons/hifi-queue.svg"
                sourceSize: Qt.size(96,96)
                fillMode: Image.PreserveAspectFit
                opacity: queueKey.available ? 1 : 0.38
            }
        }

        ActionButton {
            id: spareKey
            objectName: "mediaDeckSpareSquareKey"
            anchors { right: parent.right; rightMargin: -searchRow.flankOffset; verticalCenter: parent.verticalCenter }
            width: sourceKey.width
            height: sourceKey.height
            visible: bay.hasQueue
            readonly property string ejectTicket: bay.deckHost.deckEjectTicket ?? bay.deckHost.hifiEjectTicket ?? ""
            available: !bay.discovery && bay.browserActionsEnabled && !!ejectTicket
            keepVerifiedMoldedGlow: !bay.discovery && bay.browserActionsEnabled && !!bay.deckHost.deckEjectRetainLight
            hoverWhenUnavailable: keepVerifiedMoldedGlow
            readonly property bool lit: available || keepVerifiedMoldedGlow
            readonly property bool restartWarning: !!bay.deckHost.radioRecoveryArmed
            property string pressedTicket: ""
            onPressedChanged: if (pressed) pressedTicket = ejectTicket
            idleFillColor: bay.plasticMaterial.base
            idleBorderColor: bay.plasticMaterial.edge
            raisedUnavailableMoldedCap: true
            moldedInkStates: bay.moldedKeys
            plasticMaterial: bay.moldedKeys ? bay.plasticMaterial : null
            showLabel: false
            moldedStateGlowUsesConfiguredColors: true
            idleContentGlowColor: Colors.red
            hoverContentGlowColor: Colors.red
            pressedContentGlowColor: Colors.red
            selectedContentGlowColor: Colors.red
            keyboardSelectedContentGlowColor: Colors.red
            hoverBorderColor: Colors.red
            pressedBorderColor: Colors.red
            contentGlowIdleOpacity: lit ? (restartWarning ? 0.74 : 0.50) : 0
            contentGlowHoverOpacity: restartWarning ? 0.83 : 0.64
            Accessible.role: Accessible.Button
            Accessible.name: bay.deckHost.radioRecoveryMode
                ? (bay.deckHost.radioRecoveryArmed ? "Confirm restart Hi-Fi Radio" : "Restart Hi-Fi Radio")
                : bay.deckHost.libraryPlayerNeedsUpdate ? "Update idle Library player" : "Eject idle Library player"
            Accessible.description: bay.deckHost.radioRecoveryMode
                ? "Press twice to restart only Radio and stop its current station; Library is unchanged"
                : bay.deckHost.physicalTapeA ? "Right-click the seated cassette to eject it"
                : bay.deckHost.hifiEjectStatus || "Only available for a verified idle older player"
            onTriggered: mouseEvent => {
                const ticket = mouseEvent ? pressedTicket : ejectTicket;
                if (ticket && ticket === ejectTicket) {
                    if (typeof bay.deckHost.requestDeckEject === "function")
                        bay.deckHost.requestDeckEject(ticket);
                    else bay.deckHost.requestHifiEject(ticket);
                }
                pressedTicket = "";
            }
            MediaTransportGlyph {
                objectName: "mediaDeckEjectArtwork"
                anchors.centerIn: parent
                width: Math.max(0, Math.min(spareKey.artworkFaceWidth, spareKey.artworkFaceHeight) - 3)
                height: width
                symbol: "eject"
                ink: spareKey.lit && !spareKey.pressed ? Colors.white : Colors.black
                engravedCut: bay.plasticMaterial.recess
                engravedLip: Qt.alpha(bay.plasticMaterial.highlight, 0.45)
            }
        }

        RoundListKey {
            id: miniStar
            objectName: "mediaDeckMiniStarKey"
            anchors {
                left: bay.hasQueue ? spareKey.right : sourceKey.right
                leftMargin: 3
                verticalCenter: parent.verticalCenter
                // Center the entire visible column between the mode row and
                // the search row, not just the first two buttons on Search.
                verticalCenterOffset: (bay.listKeyBankTop
                    - (bay.showAddQueueKey ? addQueueKey.height + bay.listKeyGap : 0)
                    - (bay.showRemoveListKey ? removeListKey.height + bay.listKeyGap : 0)) / 2
            }
            idleContentGlowColor: Colors.magenta
            idleForegroundColor: Colors.magenta
            readonly property bool libraryFavorite: !!bay.deckHost.libraryFavoriteContext
            readonly property bool saved: libraryFavorite ? !!bay.deckHost.libraryFavoriteSaved : !!bay.deckHost.favoriteCandidateSaved
            property string pressedStationId: ""
            property bool pressedLibrary: false
            available: bay.localBrowser && (libraryFavorite
                ? !!bay.deckHost.canToggleLibraryFavorite : !!bay.deckHost.canToggleRadioFavorite)
            selected: available && saved
            selectedFillColor: idleFillColor
            selectedBorderColor: Colors.magenta
            Accessible.role: Accessible.Button
            Accessible.name: (saved ? "Remove " : "Save ") + (libraryFavorite ? "song" : "station") + (saved ? " from Favorites" : " to Favorites")
            Accessible.description: "Toggle the highlighted favorite without changing playback"
            onPressedChanged: if (pressed) {
                pressedLibrary = libraryFavorite;
                pressedStationId = pressedLibrary ? bay.deckHost.libraryFavoriteCandidate?.path || ""
                    : bay.deckHost.favoriteCandidateId || "";
            }
            onTriggered: {
                const stationId = pressedStationId;
                pressedStationId = "";
                if (!stationId || pressedLibrary !== libraryFavorite) return;
                if (pressedLibrary) bay.deckHost.toggleLibraryFavorite(stationId);
                else bay.deckHost.toggleRadioFavorite(stationId);
            }
            FavoriteStar {
                objectName: "mediaDeckMiniStarArtwork"
                anchors.centerIn: parent
                width: Math.min(miniStar.artworkFaceWidth, miniStar.artworkFaceHeight) - 2
                height: width
                opacity: miniStar.available ? (miniStar.saved ? 1 : 0.86) : 0.38
            }
        }

        RoundListKey {
            id: addQueueKey
            objectName: "mediaDeckAddQueueKey"
            anchors { top: miniStar.bottom; topMargin: bay.listKeyGap; horizontalCenter: miniStar.horizontalCenter }
            z: 1
            visible: bay.showAddQueueKey
            readonly property bool actionReady: visible && bay.localBrowser && !bay.outputMode && !bay.folderMode
                && !!bay.deckHost.queueAddTicket
            available: visible && bay.localBrowser && !bay.outputMode && !bay.folderMode
                && (actionReady || bay.deckHost.queueAddLooksReady === true)
            interactive: actionReady
            idleForegroundColor: Colors.cyan
            idleContentGlowColor: Colors.cyan
            Item {
                id: queuePlus
                objectName: "mediaDeckAddQueueArtwork"
                anchors.centerIn: parent
                width: Math.min(addQueueKey.artworkFaceWidth, addQueueKey.artworkFaceHeight) - 2
                height: width
                readonly property color ink: addQueueKey.pressed ? Colors.black : Colors.cyan
                opacity: addQueueKey.available ? 0.86 : 0.38

                Rectangle {
                    anchors.centerIn: parent
                    width: parent.width * 0.62
                    height: 1.6
                    radius: 0.45
                    color: queuePlus.ink
                }
                Rectangle {
                    anchors.centerIn: parent
                    width: 1.6
                    height: parent.height * 0.62
                    radius: 0.45
                    color: queuePlus.ink
                }
            }
            property string pressedTicket: ""
            onPressedChanged: if (pressed) pressedTicket = bay.deckHost.queueAddTicket || ""
            Accessible.role: Accessible.Button
            Accessible.name: bay.deckHost.splitRadioView ? "Add highlighted station to queue" : "Add highlighted item to queue"
            Accessible.description: "Adds without loading or playing the highlighted item"
            onTriggered: mouseEvent => {
                const ticket = mouseEvent ? pressedTicket : bay.deckHost.queueAddTicket;
                pressedTicket = "";
                if (actionReady && ticket && ticket === bay.deckHost.queueAddTicket)
                    bay.deckHost.addHighlightedToQueue(ticket);
            }
        }

        RoundListKey {
            id: removeListKey
            objectName: "mediaDeckRemoveListKey"
            anchors { top: bay.showAddQueueKey ? addQueueKey.bottom : miniStar.bottom; topMargin: bay.listKeyGap; horizontalCenter: miniStar.horizontalCenter }
            z: 1
            visible: bay.showRemoveListKey
            available: !bay.discovery && visible && bay.browserActionsEnabled && !!bay.deckHost.listRemoveTicket
            idleForegroundColor: Colors.yellow
            idleContentGlowColor: Colors.yellow
            Rectangle {
                objectName: "mediaDeckRemoveListArtwork"
                anchors.centerIn: parent
                width: Math.max(0, Math.min(removeListKey.artworkFaceWidth, removeListKey.artworkFaceHeight) - 2) * 0.62
                height: 1.6
                radius: 0.45
                color: removeListKey.pressed ? Colors.black : Colors.yellow
                opacity: removeListKey.available ? 0.86 : 0.38
            }
            property string pressedTicket: ""
            onPressedChanged: if (pressed) pressedTicket = bay.deckHost.listRemoveTicket || ""
            Accessible.role: Accessible.Button
            Accessible.name: bay.queueMode || ["radio-browser", "local-mpd"].includes(bay.deckHost.catalogSource)
                ? "Remove highlighted entry from queue" : "Remove highlighted entry from Favorites"
            Accessible.description: "Removes only the selected list entry, not the media or current playback"
            onTriggered: mouseEvent => {
                const ticket = mouseEvent ? pressedTicket : bay.deckHost.listRemoveTicket;
                pressedTicket = "";
                if (ticket && ticket === bay.deckHost.listRemoveTicket)
                    bay.deckHost.removeHighlightedFromList(ticket);
            }
        }

        // Keep the deeper search cut. Focus still changes only
        // the magenta engraving, not the typing footprint or the search row.
        PlasticEngravedInset {
            id: searchCut
            objectName: "mediaDeckOuterSearchBevel"
            anchors.fill: queryBezel
            anchors.margins: -5
            material: bay.plasticMaterial
            ink: bay.searchPowered ? Colors.magenta : bay.plasticMaterial.recess
            notchedOuterFacet: true
            innerCornerFacets: true
            deeperInnerCornerFacets: true
            lipWidth: bay.searchPowered && bay.searchEditing ? 2 : 1
        }

        Rectangle {
            id: queryBezel
            objectName: "mediaDeckSearchBezel"
            // The outer bevel is a sibling; clip only the glass and its contents.
            clip: true
            anchors {
                left: searchKey.right; right: sourceKey.left
                top: parent.top; bottom: parent.bottom
                leftMargin: 7 + searchRow.flankOffset; rightMargin: 7 + searchRow.flankOffset
            }
            color: bay.plasticMaterial.recess
            radius: 2
            border.width: 0

            PlasticControlRecess {
                objectName: "mediaDeckSearchPlasticRecess"
                anchors.fill: parent
                anchors.margins: searchCut.lipWidth
                material: bay.plasticMaterial
            }

            // A glass face inside the existing cut; no pointer handler and
            // no overlap with the outer magenta lip or bevel.
            Loader {
                objectName: "mediaDeckSearchGlass"
                anchors.fill: parent
                anchors.margins: searchCut.lipWidth + 2
                sourceComponent: bay.searchGlassTexture
                active: bay.visible && !!bay.searchGlassTexture
            }

            Rectangle {
                objectName: "mediaDeckSearchPowerShade"
                anchors.fill: parent
                anchors.margins: searchCut.lipWidth + 2
                color: "black"
                opacity: bay.searchPowered ? 0 : 1
                Behavior on opacity { NumberAnimation { duration: 100 } }
            }

            TextInput {
                id: searchInput
                objectName: "mediaDeckSearchInput"
                anchors { fill: parent; leftMargin: 7; rightMargin: 7; topMargin: 6; bottomMargin: 5 }
                color: Colors.magenta
                selectionColor: Colors.magenta
                selectedTextColor: Colors.black
                cursorDelegate: Item { width: 0; height: 0; visible: false }
                font.pixelSize: 12
                clip: true
                autoScroll: true
                enabled: bay.searchPowered
                activeFocusOnTab: enabled
                visible: bay.searchPowered && !bay.discovery && !bay.outputMode && (bay.deckHost.catalogSource !== "favorites" && !bay.deckHost.libraryFavoritesView)
                readOnly: bay.outputMode || bay.queueMode || (bay.deckHost.catalogSource === "favorites" || bay.deckHost.libraryFavoritesView)
                    || !!bay.deckHost.weatherBrowserVisible
                Keys.priority: Keys.BeforeItem
                Keys.onPressed: event => {
                    if (event.key !== Qt.Key_Return && event.key !== Qt.Key_Enter) return;
                    if (!searchInput.activeFocus || searchInput.readOnly) return;
                    event.accepted = true;
                    if (event.isAutoRepeat || !searchKey.available) return;
                    bay.searchEnterDown = true;
                    bay.searchEnterMode = bay.deckHost.catalogSource;
                }
                Keys.onReleased: event => {
                    if (event.key !== Qt.Key_Return && event.key !== Qt.Key_Enter) return;
                    if (!searchInput.activeFocus || searchInput.readOnly) return;
                    event.accepted = true;
                    if (event.isAutoRepeat) return;
                    const submit = bay.searchEnterDown && searchKey.available
                        && bay.searchEnterMode === bay.deckHost.catalogSource;
                    bay.searchEnterDown = false;
                    bay.searchEnterMode = "";
                    if (submit) bay.deckHost.searchLibrary();
                }
                onActiveFocusChanged: if (!activeFocus) bay.searchEnterDown = false
                onReadOnlyChanged: if (readOnly) bay.searchEnterDown = false
            }
            TextInput {
                id: discoveryInput
                objectName: "mediaDeckDiscoveryQuery"
                anchors.fill: searchInput
                visible: bay.searchPowered && !!bay.discovery
                enabled: bay.searchPowered
                readOnly: !bay.discovery?.canEdit
                text: bay.discovery?.query ?? ""
                color: Colors.magenta
                selectionColor: Colors.magenta
                selectedTextColor: Colors.black
                cursorDelegate: Item { width: 0; height: 0; visible: false }
                font.pixelSize: 12
                clip: true
                autoScroll: true
                maximumLength: 120
                activeFocusOnTab: visible && !readOnly
                Accessible.name: bay.discovery?.directory ? "Filter " + bay.discovery.displayName + " sources" : (bay.discovery?.displayName ?? "") + " search"
                onTextEdited: if (bay.discovery) bay.discovery.query = text
                onAccepted: if (bay.discovery) bay.discovery.search()
            }
            // The Post Apollo writing hand follows the insertion point.
            // Limit the decorative tail to the bezel, not the neighbor keys.
            Item {
                anchors.fill: parent
                clip: true
                AnimatedTextCursor {
                    objectName: "mediaDeckSearchWritingCaret"
                    input: bay.searchFocusEditor
                    visible: bay.searchFocusEditor.activeFocus && bay.searchFocusEditor.enabled && !bay.searchFocusEditor.readOnly
                }
            }

            GohuText {
                objectName: "mediaDeckSearchHint"
                anchors {
                    left: parent.left; right: parent.right
                    leftMargin: 7; rightMargin: 7
                    verticalCenter: parent.verticalCenter
                }
                elide: Text.ElideRight
                visible: bay.searchPowered && (bay.discovery ? (!discoveryInput.text.length && !discoveryInput.activeFocus)
                    : bay.outputMode || (bay.deckHost.catalogSource === "favorites" || bay.deckHost.libraryFavoritesView)
                    || (!searchInput.text.length && !searchInput.activeFocus))
                text: bay.discovery ? (bay.discovery.directory ? "FILTER " + bay.discovery.displayName.toUpperCase() + " SOURCES"
                    : "ARTIST / TRACK / GENRE")
                    : bay.outputMode ? "OUTPUT / MOVE TO CHOOSE"
                    : bay.queueMode ? "QUEUE / SCROLL TO CHOOSE"
                    : bay.deckHost.libraryFavoritesView ? "LIBRARY FAVORITES / CHOOSE A SAVED SONG"
                    : bay.deckHost.catalogSource === "favorites" ? "FAVORITES / CHOOSE A SAVED STATION"
                    : bay.deckHost.catalogSource === "radio-browser"
                      ? "NAME / TAG:JAZZ / COUNTRY:US"
                      : "ARTIST / SONG / ALBUM"
                font.pixelSize: 10
                opacity: 0.55
                color: Colors.magenta
            }
        }

        ActionButton {
            idleFillColor: available ? bay.plasticMaterial.base : Qt.darker(bay.plasticMaterial.base, 1.24)
            raisedUnavailableMoldedCap: true
            moldedInkStates: bay.moldedKeys
            plasticMaterial: bay.moldedKeys ? ({
                base: idleFillColor, edge: idleBorderColor,
                highlight: bay.plasticMaterial.highlight, recess: bay.plasticMaterial.recess, deepIconCut: true
                }) : null
            idleBorderColor: bay.plasticMaterial.edge
            id: searchKey
            objectName: "mediaDeckSearchKey"
            keyboardPressPaint: bay.searchEnterDown
            moldedLeftSocketLip: Qt.tint(bay.plasticMaterial.edge, Qt.alpha(bay.plasticMaterial.highlight, 0.76))
            moldedLeftSocketHoverFollowsRim: true
            // Keep the horizontal datum independent of the taller button,
            // without lifting the remaining 30px row.
            anchors.verticalCenter: parent.verticalCenter
            x: Number.isFinite(bay.searchKeyCenterX)
                ? bay.searchKeyCenterX - searchRow.x - width / 2
                : -searchRow.flankOffset - (width - searchRow.height) / 2
            width: height
            height: searchRow.height + 6
            showLabel: false
            Accessible.role: Accessible.Button
            Accessible.name: "Search"
            available: bay.discovery ? bay.discovery.canSearch : !bay.empressMode && (!bay.moldedKeys || bay.browserActionsEnabled) && !bay.controller.busy
                       && !bay.outputMode && !bay.queueMode && !bay.folderMode && (bay.deckHost.catalogSource !== "favorites" && !bay.deckHost.libraryFavoritesView)
                       && !bay.deckHost.weatherBrowserVisible
            onClicked: { if (bay.discovery) bay.discovery.search(); else bay.deckHost.searchLibrary(); }
            Image {
                id: telescopeArt
                objectName: "mediaDeckRemoteSearchArtwork"
                anchors.centerIn: parent
                width: Math.max(0, Math.min(searchKey.artworkFaceWidth, searchKey.artworkFaceHeight) - 6)
                height: width
                fillMode: Image.PreserveAspectFit
                source: bay.localSearchScope
                    ? (searchKey.available ? "../assets/icons/local-search-microscope.svg"
                                           : "../assets/icons/local-search-microscope-inset.svg")
                    : (searchKey.available ? "../assets/icons/remote-search-telescope.svg"
                                           : "../assets/icons/remote-search-telescope-inset.svg")
                sourceSize.width: 128
                sourceSize.height: 128
                smooth: true
            }
            // A live accent along the lens opening, not the square socket.
            // The button's existing sampled art glow also sees this edge.
            Image {
                objectName: "mediaDeckSearchLensEdge"
                anchors.fill: telescopeArt
                source: bay.localSearchScope ? "../assets/icons/hifi-local-search-lens-edge.svg"
                                             : "../assets/icons/hifi-search-lens-edge.svg"
                sourceSize: telescopeArt.sourceSize
                fillMode: Image.PreserveAspectFit
                smooth: true
                visible: searchKey.available
            }
        }
    }

    Row {
        id: navigationRig
        enabled: bay.browserActionsEnabled
        anchors {
            top: searchRow.bottom
            topMargin: 2 + bay.navigationOffset
            left: parent.left
            right: parent.right
        }
        height: 160
        spacing: 6

        // Leftmost vertical slider: precise result-by-result movement.
        SelectorSlider {
            id: resultSlider
            objectName: "mediaDeckTrackSelector"
            interactionHoverColor: Colors.orange
            handleGlowColor: Colors.cyan
            handlePressedGlowColor: Colors.magenta
            verticalGrooveGlowColor: Colors.cyan
            verticalHandlePaintWidthScale: 22 / hardwareThumbWidth
            verticalHandlePaintHeightScale: 36 / hardwareThumbLength
            handleColor: tuningJoystick.faceColor
            facetedJoystickGrip: true
            insetPlastic: Object.assign({}, bay.plasticMaterial, { shallowSliderBevel: true, deeperInnerCornerFacets: true, solidUnpowered: true, unpoweredGrayWash: 0.10 })
            width: 40
            height: 151
            anchors.verticalCenter: parent.verticalCenter
            count: bay.browserRows.length
            currentIndex: bay.browserIndex
            sideLabel: "TRACK"
            indexInteraction: "legacy"
            enabledSlider: bay.browserActionsEnabled && (bay.localBrowser || bay.queueMode) && count > 1
            onIndexRequested: function(index) {
                bay.highlightBrowserRow(index);
            }
        }

        // A remains track-side with X above. Y sits above B at right;
        // leave the center/legend frame and the outer instruments fixed.
        Item {
            id: faceControls
            objectName: "mediaDeckBrowserFaceControls"
            width: Math.max(0, navigationRig.width - resultSlider.width - 150 - 2*navigationRig.spacing)
            height: navigationRig.height

            Item {
                id: faceCluster
                objectName: "mediaDeckBrowserFaceDiamond"
                anchors {
                    left: parent.left
                    leftMargin: Math.min(2, Math.max(0, faceControls.width-width))
                }
                readonly property int keySize: Math.max(18, Math.min(36, Math.floor((faceControls.width-8)/3)))
                readonly property int selectSize: Math.round((keySize - 7) * Math.sqrt(2.5)) + 11
                // Grow A about its center without moving the neighboring registration.
                readonly property int selectCapGrowth: 4
                readonly property int beanHeight: Math.round(keySize * 0.53) + 3
                readonly property int beanWidth: Math.round(selectSize * 0.93)
                readonly property int beanX: Math.floor((selectSize - beanWidth)/2)
                readonly property int selectY: beanHeight + 3
                readonly property int backX: selectSize + 6
                readonly property int backY: selectY + Math.round(selectSize * 0.71)
                readonly property real backCenterX: viewMetrics.x - x + resultsMetric.x
                    + resultsPrefix.advanceWidth
                    + (resultsU.boundingRect.x + resultsU.boundingRect.width
                        + resultsU.advanceWidth + resultsL.boundingRect.x) / 2
                readonly property real adjustedBackX: Math.round(backCenterX - keySize / 2)
                readonly property int adjustedBackY: {
                    const side = adjustedBackX + keySize/2 - selectSize/2;
                    const clearance = (selectSize + keySize)/2 + 1;
                    const below = selectY + selectSize/2 +
                        Math.sqrt(Math.max(0, clearance*clearance - side*side)) - keySize/2;
                    return Math.max(backY + 2, Math.ceil(below));
                }
                readonly property int viewX: selectSize + 3
                readonly property int viewY: adjustedBackY - beanWidth - 4
                width: backX + keySize
                // Keep the existing layout frame, including the clearance
                // below the caps for the legend and radio paging button.
                height: Math.max(selectY + selectSize + 3 + beanHeight, backY + keySize)
                y: Math.round(tuningJoystick.y + tuningJoystick.restCenterY - height/2)

                Repeater {
                    model: [
                        { key: "A", name: "Select highlighted item", object: "mediaDeckBrowserSelectKey" },
                        { key: "B", name: "Back one view", object: "mediaDeckBrowserBackKey" },
                        { key: "X", name: "Load selection", object: "mediaDeckBrowserLoadKey" },
                        { key: "Y", name: "Cycle browser view", object: "mediaDeckBrowserViewKey" }
                    ]
                    ActionButton {
                        id: physicalFace
                        required property var modelData
                        objectName: modelData.object
                        Component.onCompleted: {
                            if (selectKey) bay.shortcutSelectFace = physicalFace;
                        }
                        Component.onDestruction: {
                            if (bay.shortcutSelectFace === physicalFace) bay.shortcutSelectFace = null;
                        }
                        idleFillColor: selectKey ? SelectCap.fill(bay.roundFaceCapColor, Colors.omnitrix)
                            : backKey ? mediaBackCapFill
                            : bay.plasticMaterial.base
                        idleBorderColor: bay.plasticMaterial.edge
                        raisedUnavailableMoldedCap: true
                        moldedInkStates: bay.moldedKeys
                        readonly property bool selectKey: modelData.key === "A"
                        readonly property bool backKey: modelData.key === "B"
                        mediaRoundHardware: selectKey || backKey
                        mediaBackHardware: backKey
                        mediaBackHardwareBase: bay.roundFaceCapColor
                        beanMoldedFace: !circularMoldedFace
                        beanFacesLeft: modelData.key === "Y"
                        beanArcAroundNeighbor: beanMoldedFace
                        matchMoldedHitShape: true
                        plasticMaterial: bay.moldedKeys ? ({
                            base: idleFillColor, edge: idleBorderColor,
                            highlight: bay.plasticMaterial.highlight, recess: bay.plasticMaterial.recess
                        }) : null
                        // B's optical offset does not move Y or its layout datum.
                        x: selectKey ? -faceCluster.selectCapGrowth / 2 : backKey ? faceCluster.adjustedBackX + 4
                            : modelData.key === "X" ? faceCluster.beanX : faceCluster.viewX
                        y: selectKey ? faceCluster.selectY - faceCluster.selectCapGrowth / 2 : backKey ? faceCluster.adjustedBackY + 5
                            : modelData.key === "X" ? 0 : faceCluster.viewY
                        width: selectKey ? faceCluster.selectSize + faceCluster.selectCapGrowth : backKey ? faceCluster.keySize
                            : beanFacesLeft ? faceCluster.beanHeight : faceCluster.beanWidth
                        height: beanMoldedFace ? (beanFacesLeft ? faceCluster.beanWidth : faceCluster.beanHeight) : width
                        label: backKey ? BackLegend.glyph : modelData.key
                        showLabel: !selectKey
                        Loader {
                            anchors.fill: parent
                            active: physicalFace.selectKey
                            sourceComponent: MediaDeckActionFaceGlyph {
                                objectName: "mediaDeckSelectStarEngraving"
                                cap: physicalFace
                                symbol: "four-point-star"
                            }
                        }
                        labelCenterOffsetX: backKey ? BackLegend.opticalInsetX() : beanFacesLeft ? 1.5 : 0
                        labelCenterOffsetY: backKey ? BackLegend.opticalInsetY() : 0
                        idleContentGlowColor: selectKey ? Colors.omnitrix : backKey ? Colors.red
                            : modelData.key === "Y" ? Colors.yellow : Colors.cyan
                        idleForegroundColor: selectKey ? SelectCap.legend(Colors.green)
                            : backKey ? mediaBackLegendInk : idleContentGlowColor
                        keepAvailableLabelInks: circularMoldedFace
                        contentGlowIdleOpacity: selectKey && circularMoldedFace ? SelectCap.idleGlow : circularMoldedFace ? 0.61 : VisualLanguage.actionContentIdleOpacity
                        contentGlowHoverOpacity: selectKey && circularMoldedFace ? SelectCap.hoverGlow : circularMoldedFace ? 0.78 : VisualLanguage.actionContentHoverOpacity
                        labelPixelSize: selectKey ? 16 : backKey ? BackLegend.pixelSize(width) : 13
                        contentPadding: 3
                        available: bay.canActivateFaceKey(modelData.key)
                        activeFocusOnTab: available || activeFocus
                        property bool weatherOnPress: false
                        property var weatherPressTicket: null
                        onPressedChanged: if (pressed) {
                            weatherOnPress = bay.weatherTune;
                            weatherPressTicket = weatherOnPress ? bay.deckHost.weatherTuneTicket(modelData.key) : null;
                        }
                        onAvailableChanged: if (!available && activeFocus) focus = false
                        Accessible.role: Accessible.Button
                        Accessible.name: {
                            const key = modelData.key;
                            if (bay.discovery && key === "X") return bay.discovery.officialTrack
                                ? "Open official track page" : "Open official provider site";
                            if (bay.discovery && key === "Y") return "Download selected track";
                            if (bay.discovery && key === "A") return "Choose highlighted provider";
                            if (bay.discovery && key === "B") return "Back from " + bay.discovery.displayName;
                            if (bay.outputMode)
                                return key === "B" ? "Back from Hi-Fi Output" : "Choose highlighted output";
                            if (bay.queueMode)
                                return ({A: "Highlight queue item", B: "Back from Queue",
                                    X: "Remove queued station", Y: "Cycle queue view"})[key];
                            if (bay.folderMode)
                                return key === "B" ? "Back from folder" : "Open highlighted folder row";
                            if (bay.weatherTune) return key === "A" ? "Load selected Weather Radio station"
                                : key === "X" ? "Select highlighted Weather Radio station" : modelData.name;
                            if (bay.combinedBrowserKeys && key === "A") return "Select and load highlighted item";
                            if (bay.combinedBrowserKeys && key === "X") return "Select highlighted item";
                            return modelData.name;
                        }
                        Accessible.onPressAction: bay.activateFaceKey(modelData.key)
                        onClicked: {
                            if (weatherOnPress !== bay.weatherTune) return;
                            if (weatherOnPress) bay.activateFaceKey(modelData.key, weatherPressTicket);
                            else bay.activateFaceKey(modelData.key);
                        }
                        Keys.onPressed: event => {
                            if (event.modifiers !== Qt.NoModifier
                                || ![Qt.Key_Return, Qt.Key_Enter, Qt.Key_Space].includes(event.key)) return;
                            event.accepted = true;
                            if (!event.isAutoRepeat) bay.activateFaceKey(modelData.key);
                        }
                    }
                }
            }

            // Keep the original U/L registration and NEXT 50 spacer without
            // painting or exposing the retired legend labels.
            Item {
                id: viewMetrics
                objectName: "mediaDeckBrowserViewMetrics"
                visible: false
                Accessible.ignored: true
                anchors { top: faceCluster.bottom; horizontalCenter: faceCluster.horizontalCenter; topMargin: 2 }
                width: sourceMetric.implicitWidth + 2*dotMetric.implicitWidth
                    + resultsMetric.implicitWidth + nowMetric.implicitWidth + 8
                height: Math.max(sourceMetric.implicitHeight, dotMetric.implicitHeight,
                    resultsMetric.implicitHeight, nowMetric.implicitHeight)
                GohuText { id: sourceMetric; text: "Source"; font.pixelSize: 9 }
                GohuText { id: dotMetric; text: "·"; font.pixelSize: 9 }
                GohuText {
                    id: resultsMetric
                    objectName: "mediaDeckBrowserResultsMetric"
                    text: "Results"
                    font.pixelSize: 9
                    x: sourceMetric.implicitWidth + dotMetric.implicitWidth + 4
                }
                GohuText { id: nowMetric; text: "Now"; font.pixelSize: 9 }
            }
            TextMetrics { id: resultsPrefix; font: resultsMetric.font; text: "Res" }
            TextMetrics { id: resultsU; font: resultsMetric.font; text: "u" }
            TextMetrics { id: resultsL; font: resultsMetric.font; text: "l" }
            ActionButton {
                id: radioPageKey
                objectName: "mediaDeckBrowserRadioPageKey"
                anchors { top: viewMetrics.bottom; topMargin: 3 }
                // The curvature of X makes a matching rectangle look too far
                // right. Let the pager sit just left of that bounding edge.
                x: faceCluster.x + faceCluster.beanX - 3
                idleFillColor: bay.plasticMaterial.base
                idleBorderColor: bay.plasticMaterial.edge
                raisedUnavailableMoldedCap: true
                moldedInkStates: bay.moldedKeys
                plasticMaterial: bay.moldedKeys ? ({
                    base: idleFillColor, edge: idleBorderColor,
                    highlight: bay.plasticMaterial.highlight, recess: bay.plasticMaterial.recess
                }) : null
                width: Math.min(parent.width, 76)
                height: 16
                label: "NEXT 50"
                labelPixelSize: 9
                available: bay.localBrowser && bay.deckHost.catalogSource === "radio-browser"
                    && !!bay.deckHost.nextBrowseCursor && !bay.controller.busy
                onClicked: if (available) bay.deckHost.nextRadioPage()
            }
        }

        // Larger tuning encoder at the right end of the control bay.
        Item {
            id: tuningBay
            width: 150
            height: navigationRig.height
            // Availability turns off the lamps, not the molded hardware.
            SelectorJoystick {
                id: tuningJoystick
                objectName: "mediaDeckTuningJoystick"
                legendFace: Component {
                    CredenzaEngravedText {
                        objectName: "selectorJoystickLegend"
                        text: tuningJoystick.legend
                        ink: tuningJoystick.legendInk
                        pixelSize: tuningJoystick.legendPixelSize
                        alignment: Text.AlignHCenter
                        sharpDeepCut: true
                    }
                }
                hoverColor: Colors.cyan
                interactionHoverColor: Colors.yellow
                litAtRest: true
                idleWashOpacity: VisualLanguage.metalCapIdleWashOpacity
                hoverWashOpacity: VisualLanguage.metalCapActiveWashOpacity
                heldWashOpacity: VisualLanguage.metalCapActiveWashOpacity
                keyDirection: bay.arrowKeyDirection
                focusedKeyFeedback: true
                exposedGrabOutline: true
                socketDiameterReduction: 4
                anchors.centerIn: parent
                // Mirror the painted socket backing to the track bevel,
                // not the larger invisible tuner layout footprint.
                anchors.horizontalCenterOffset: (tuningBay.width + width)/2
                    - socketPaintRight + resultSlider.insetOuterOverhang
                interactive: bay.browserActionsEnabled && (bay.discovery || bay.deckHost.transportMode === "mpd")
                    && bay.browserRows.length > 0 && (bay.weatherTune || bay.discovery || bay.outputMode
                        || bay.queueMode || bay.folderMode || !bay.controller.busy)
                onStepped: function(horizontal, vertical) {
                    if (!interactive) return
                    if (bay.weatherTune) {
                        const delta = vertical || horizontal;
                        if (delta) bay.highlightBrowserRow(bay.browserIndex + delta);
                        return;
                    }
                    if (vertical) bay.highlightBrowserRow(Math.max(0, bay.browserIndex + vertical))
                    if (bay.discovery) return;
                    if (horizontal && bay.queueMode) bay.deckHost.deckQueueViewZone = Math.max(0, Math.min(2, bay.deckHost.deckQueueViewZone + horizontal))
                    else if (horizontal && !bay.outputMode && !bay.folderMode) bay.deckHost.navigationZone = Math.max(0, Math.min(2, bay.deckHost.navigationZone + horizontal))
                }
                onRotated: function(steps) {
                    if (interactive && bay.weatherTune) bay.highlightBrowserRow(bay.browserIndex + steps);
                    else if (interactive && (bay.discovery || bay.outputMode || bay.queueMode || bay.folderMode)) bay.highlightBrowserRow(Math.max(0, Math.min(bay.browserRows.length - 1, bay.browserIndex + steps * 5)))
                    else if (interactive) bay.deckHost.tuneToGroup(Math.max(0, Math.min(bay.deckHost.tuningGroups.length - 1, bay.deckHost.tuningGroup + steps)))
                }
                onFlicked: function(x, y) {
                    if (interactive && Math.abs(y) > Math.abs(x)) {
                        const last = bay.browserRows.length - 1
                        const target = bay.browserIndex + (y > 0 ? 5 : -5)
                        bay.highlightBrowserRow(Math.max(0, Math.min(last, target)))
                    }
                }
                onSelectionRequested: {
                    if (interactive && bay.weatherTune) bay.activateFaceKey("X");
                    else if (interactive && (bay.discovery || bay.outputMode || bay.queueMode || bay.folderMode)) bay.activateFaceKey("A");
                    else if (interactive) bay.deckHost.selectHighlighted();
                }
            }
        }
    }
    // A thin speaker grille sits on the housing without taking any input.
    // Fit between actual cap bounds and the tuner, not their layout cells.
    Item {
        id: speakerGrille
        objectName: "mediaDeckControlSpeakerGrille"
        readonly property real leftClear: navigationRig.x + faceControls.x + Math.max(
            faceCluster.x + faceCluster.childrenRect.x + faceCluster.childrenRect.width,
            radioPageKey.x + radioPageKey.width) + 8
        readonly property real rightClear: navigationRig.x + tuningBay.x + tuningJoystick.x - 8
        readonly property real railWidth: Math.max(0, rightClear - leftClear)
        x: Math.round(leftClear + (railWidth - width) / 2)
        y: Math.round(navigationRig.y + tuningJoystick.y + tuningJoystick.restCenterY - height / 2)
        width: Math.floor(Math.min(144, railWidth))
        height: 76
        visible: bay.moldedKeys && width >= 18
        enabled: false
        Accessible.ignored: true

        // Two restrained contact bands keep the grille physically proud
        // without producing a single hard floating outline.
        Rectangle {
            x: -2; y: 1
            width: parent.width + 3; height: parent.height + 2
            radius: 7
            color: Qt.alpha(Qt.darker(bay.plasticMaterial.recess, 1.5), .24)
        }
        Rectangle {
            objectName: "mediaDeckSpeakerGrilleCast"
            x: -1; y: 2
            width: parent.width + 1; height: parent.height
            radius: 6
            color: Qt.alpha(Qt.darker(bay.plasticMaterial.recess, 1.5), .54)
        }
        Rectangle {
            objectName: "mediaDeckSpeakerGrillePlate"
            anchors.fill: parent
            radius: 6
            border.width: 1
            border.color: Qt.tint(bay.plasticMaterial.edge, Qt.alpha("#918996", .48))
            gradient: Gradient {
                GradientStop { position: 0; color: "#514958" }
                GradientStop { position: .32; color: "#37313e" }
                GradientStop { position: 1; color: "#2c2532" }
            }
            Rectangle {
                anchors.fill: parent
                anchors.margins: 2
                radius: 4
                color: "#17121a"
            }
        }
        Canvas {
            objectName: "mediaDeckSpeakerGrilleRecessedHash"
            anchors.fill: parent
            anchors.margins: 4
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                ctx.lineWidth = 1.05;
                ctx.lineCap = "round";
                // Staggered etched dashes form a second field underneath
                // the horizontal front ribs, never a duplicate top stripe.
                for (let row = 0; row * 5.8 < height; ++row) {
                    const y = row * 5.8 + 3.85;
                    for (let x = (row % 2 ? -1 : 3); x < width; x += 8) {
                        ctx.beginPath();
                        ctx.strokeStyle = "#503b5b";
                        ctx.moveTo(x, y + 2);
                        ctx.lineTo(x + 3.5, y);
                        ctx.stroke();
                        ctx.beginPath();
                        ctx.strokeStyle = "#271d30";
                        ctx.moveTo(x, y + 2.9);
                        ctx.lineTo(x + 3.5, y + .9);
                        ctx.stroke();
                    }
                }
            }
        }
        // An elevated rib casts onto the hashed bed before the next
        // recessed dash comes into view. The light stays in our case palette.
        Repeater {
            model: 12
            delegate: Item {
                required property int index
                objectName: "mediaDeckSpeakerGrilleRib_" + index
                anchors.horizontalCenter: parent.horizontalCenter
                width: speakerGrille.width - (index === 0 || index === 11 ? 10 : 7)
                height: 2.65
                y: 5 + index * 5.8
                Rectangle {
                    objectName: "mediaDeckSpeakerGrilleRibShadow"
                    x: -1; y: 2.25
                    width: parent.width + 1; height: 2.55
                    radius: 1.1
                    gradient: Gradient {
                        GradientStop { position: 0; color: "#d5100916" }
                        GradientStop { position: 1; color: "#00100916" }
                    }
                }
                Rectangle {
                    anchors.fill: parent
                    radius: .9
                    antialiasing: true
                    gradient: Gradient {
                        GradientStop { position: 0; color: "#877b92" }
                        GradientStop { position: .32; color: "#a398ae" }
                        GradientStop { position: .63; color: "#756880" }
                        GradientStop { position: 1; color: "#493b55" }
                    }
                }
            }
        }

    }

}
