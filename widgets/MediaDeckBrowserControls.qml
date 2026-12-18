import QtQuick
import "../components"

// Physical-style browser controls. Search entry and media actions live
// here, not as clickable overlays on the display or cassette bay.
Item {
    id: bay
    required property var deckHost
    required property var controller
    property bool moldedKeys: false
    property int navigationOffset: 0
    property real unavailableDecorationOpacity: 1.0
    readonly property real decorationOpacity: enabled ? 1.0 : unavailableDecorationOpacity
    property alias queryText: searchInput.text
    readonly property bool searchEditing: searchInput.activeFocus
    readonly property var plasticMaterial: deckHost.plasticMaterial || Colors.forestPlastic("post-apollo-black")

    readonly property bool localBrowser: enabled && deckHost.transportMode === "mpd"
    readonly property var viewLabels: ["Source", "·", "Results", "·", "Now"]
    function canActivateFaceKey(letter) {
        if (!localBrowser) return false;
        switch (letter) {
        case "A": return !!deckHost.highlightedItem?.ref && !controller.busy;
        case "B": return deckHost.navigationZone > 0;
        case "X": return !!deckHost.browserLoadCandidate && !controller.busy && !deckHost.pendingLoadController;
        case "Y": return true;
        default: return false;
        }
    }

    function activateFaceKey(letter) {
        if (!canActivateFaceKey(letter)) return false;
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
        objectName: "mediaDeckSearchRow"
        anchors { top: parent.top; left: parent.left; right: parent.right }
        height: 30

        ActionButton {
            idleFillColor: bay.plasticMaterial.base
            moldedInkStates: bay.moldedKeys
            plasticMaterial: bay.moldedKeys ? ({
                base: idleFillColor, edge: idleBorderColor,
                highlight: bay.plasticMaterial.highlight, recess: bay.plasticMaterial.recess
                }) : null
            idleBorderColor: bay.plasticMaterial.edge
            id: sourceKey
            objectName: "mediaDeckCatalogSourceKey"
            anchors { right: parent.right; top: parent.top; rightMargin: -searchRow.flankOffset }
            width: 84
            height: parent.height
            label: bay.deckHost.catalogSource === "youtube" ? "YOUTUBE"
                : bay.deckHost.catalogSource === "radio-browser" ? "RADIO"
                : bay.deckHost.catalogSource === "direct-stream" ? "PRESET" : "LIBRARY"
            labelPixelSize: 10
            available: !bay.moldedKeys || bay.enabled
            // Ordinary ActionButton: no specialized/latched selection face.
            onTriggered: bay.deckHost.toggleCatalogSource()
        }


        // Keep the deeper search cut. Focus still changes only
        // the magenta engraving, not the typing footprint or the search row.
        PlasticEngravedInset {
            id: searchCut
            objectName: "mediaDeckOuterSearchBevel"
            anchors.fill: queryBezel
            anchors.margins: -5
            opacity: bay.decorationOpacity
            material: bay.plasticMaterial
            ink: Colors.magenta
            notchedOuterFacet: true
            innerCornerFacets: true
            lipWidth: searchInput.activeFocus ? 2 : 1
        }

        Rectangle {
            id: queryBezel
            objectName: "mediaDeckSearchBezel"
            opacity: bay.decorationOpacity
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
                activeFocusOnTab: true
                readOnly: bay.deckHost.catalogSource === "direct-stream"
                onAccepted: bay.deckHost.searchLibrary()
            }
            // The Post Apollo writing hand follows the insertion point.
            // Limit the decorative tail to the bezel, not the neighbor keys.
            Item {
                anchors.fill: parent
                clip: true
                AnimatedTextCursor {
                    objectName: "mediaDeckSearchWritingCaret"
                    input: searchInput
                    visible: searchInput.activeFocus && searchInput.enabled && !searchInput.readOnly
                }
            }

            GohuText {
                anchors { left: parent.left; leftMargin: 7; verticalCenter: parent.verticalCenter }
                visible: !searchInput.text.length && !searchInput.activeFocus
                text: bay.deckHost.catalogSource === "direct-stream"
                    ? "GROOVE SALAD / PRESET"
                    : bay.deckHost.catalogSource === "radio-browser"
                      ? "NAME / TAG:JAZZ / COUNTRY:US"
                      : "ARTIST / SONG / ALBUM"
                font.pixelSize: 10
                opacity: 0.55
                color: Colors.magenta
            }
        }

        ActionButton {
            idleFillColor: bay.plasticMaterial.base
            moldedInkStates: bay.moldedKeys
            plasticMaterial: bay.moldedKeys ? ({
                base: idleFillColor, edge: idleBorderColor,
                highlight: bay.plasticMaterial.highlight, recess: bay.plasticMaterial.recess
                }) : null
            idleBorderColor: bay.plasticMaterial.edge
            id: searchKey
            objectName: "mediaDeckSearchKey"
            anchors { left: parent.left; top: parent.top; leftMargin: -searchRow.flankOffset }
            width: 79
            height: parent.height
            label: "SEARCH"
            labelPixelSize: 10
            available: (!bay.moldedKeys || bay.enabled) && !bay.controller.busy
                       && bay.deckHost.catalogSource !== "direct-stream"
            onClicked: bay.deckHost.searchLibrary()
        }
    }

    Row {
        id: navigationRig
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
            insetPlastic: Object.assign({}, bay.plasticMaterial, { shallowSliderBevel: true, solidUnpowered: true, unpoweredGrayWash: 0.10 })
            width: 40
            height: 151
            anchors.verticalCenter: parent.verticalCenter
            count: bay.deckHost.browseItems.length
            currentIndex: bay.deckHost.browseIndex
            sideLabel: "TRACK"
            indexInteraction: "legacy"
            enabledSlider: bay.deckHost.transportMode === "mpd" && count > 1
            onIndexRequested: function(index) {
                bay.deckHost.highlightRow(index);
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
                readonly property int beanHeight: Math.round(keySize * 0.53) + 3
                readonly property int beanWidth: Math.round(selectSize * 0.93)
                readonly property int beanX: Math.floor((selectSize - beanWidth)/2)
                readonly property int selectY: beanHeight + 3
                readonly property int backX: selectSize + 6
                readonly property int backY: selectY + Math.round(selectSize * 0.71)
                readonly property real backCenterX: viewLegend.resultsItem
                    ? viewLegend.x - x + viewLegend.resultsItem.x
                        + resultsPrefix.advanceWidth
                        + (resultsU.boundingRect.x + resultsU.boundingRect.width
                            + resultsU.advanceWidth + resultsL.boundingRect.x) / 2
                    : backX + keySize / 2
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
                        required property var modelData
                        objectName: modelData.object
                        idleFillColor: bay.plasticMaterial.base
                        idleBorderColor: bay.plasticMaterial.edge
                        moldedInkStates: bay.moldedKeys
                        readonly property bool selectKey: modelData.key === "A"
                        readonly property bool backKey: modelData.key === "B"
                        circularMoldedFace: selectKey || backKey
                        beanMoldedFace: !circularMoldedFace
                        beanFacesLeft: modelData.key === "Y"
                        beanArcAroundNeighbor: beanMoldedFace
                        matchMoldedHitShape: true
                        plasticMaterial: bay.moldedKeys ? ({
                            base: idleFillColor, edge: idleBorderColor,
                            highlight: bay.plasticMaterial.highlight, recess: bay.plasticMaterial.recess
                        }) : null
                        x: selectKey ? 0 : backKey ? faceCluster.adjustedBackX
                            : modelData.key === "X" ? faceCluster.beanX : faceCluster.viewX
                        y: selectKey ? faceCluster.selectY : backKey ? faceCluster.adjustedBackY
                            : modelData.key === "X" ? 0 : faceCluster.viewY
                        width: selectKey ? faceCluster.selectSize : backKey ? faceCluster.keySize
                            : beanFacesLeft ? faceCluster.beanHeight : faceCluster.beanWidth
                        height: beanMoldedFace ? (beanFacesLeft ? faceCluster.beanWidth : faceCluster.beanHeight) : width
                        label: modelData.key
                        labelCenterOffsetX: beanFacesLeft ? 1.5 : 0
                        idleContentGlowColor: selectKey ? Colors.green : backKey ? Colors.red
                            : modelData.key === "Y" ? Colors.yellow : Colors.cyan
                        idleForegroundColor: idleContentGlowColor
                        labelPixelSize: selectKey ? 16 : 13
                        contentPadding: 3
                        available: bay.canActivateFaceKey(modelData.key)
                        activeFocusOnTab: available || activeFocus
                        onAvailableChanged: if (!available && activeFocus) focus = false
                        Accessible.role: Accessible.Button
                        Accessible.name: modelData.name
                        Accessible.onPressAction: bay.activateFaceKey(modelData.key)
                        onClicked: bay.activateFaceKey(modelData.key)
                        Keys.onPressed: event => {
                            if (event.modifiers !== Qt.NoModifier
                                || ![Qt.Key_Return, Qt.Key_Enter, Qt.Key_Space].includes(event.key)) return;
                            event.accepted = true;
                            if (!event.isAutoRepeat) bay.activateFaceKey(modelData.key);
                        }
                    }
                }
            }

            Row {
                id: viewLegend
                objectName: "mediaDeckBrowserViewLegend"
                anchors { top: faceCluster.bottom; horizontalCenter: faceCluster.horizontalCenter; topMargin: 2 }
                spacing: 2
                property Item resultsItem: null
                Repeater {
                    model: bay.viewLabels
                    onItemAdded: (index, item) => { if (index === 2) viewLegend.resultsItem = item; }
                    onItemRemoved: (index, item) => { if (item === viewLegend.resultsItem) viewLegend.resultsItem = null; }
                    GohuText {
                        required property int index
                        required property string modelData
                        objectName: index % 2 ? "" : "mediaDeckBrowserView_" + modelData
                        readonly property bool lit: bay.localBrowser && bay.deckHost.navigationZone * 2 === index
                        text: modelData
                        color: lit ? Colors.yellow : Colors.orange
                        opacity: lit ? 1 : bay.decorationOpacity * 0.58
                        font.pixelSize: 9
                    }
                }
            }

            TextMetrics {
                id: resultsPrefix
                font: viewLegend.resultsItem?.font ?? Qt.font({pixelSize: 9})
                text: viewLegend.resultsItem?.text.slice(0, 3) ?? ""
            }
            TextMetrics {
                id: resultsU
                font: resultsPrefix.font
                text: viewLegend.resultsItem?.text.slice(3, 4) ?? ""
            }
            TextMetrics {
                id: resultsL
                font: resultsPrefix.font
                text: viewLegend.resultsItem?.text.slice(4, 5) ?? ""
            }
            ActionButton {
                objectName: "mediaDeckBrowserRadioPageKey"
                anchors { top: viewLegend.bottom; horizontalCenter: faceCluster.horizontalCenter; topMargin: 3 }
                idleFillColor: bay.plasticMaterial.base
                idleBorderColor: bay.plasticMaterial.edge
                moldedInkStates: bay.moldedKeys
                plasticMaterial: bay.moldedKeys ? ({
                    base: idleFillColor, edge: idleBorderColor,
                    highlight: bay.plasticMaterial.highlight, recess: bay.plasticMaterial.recess
                }) : null
                width: Math.min(parent.width, 76)
                height: 16
                visible: bay.deckHost.catalogSource === "radio-browser"
                label: "NEXT 50"
                labelPixelSize: 9
                available: bay.localBrowser && !!bay.deckHost.nextBrowseCursor && !bay.controller.busy
                onClicked: bay.deckHost.nextRadioPage()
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
                exposedGrabOutline: true
                anchors.centerIn: parent
                // The outside rail and socket are mirror points of the row,
                // even though the visible pieces have different widths.
                anchors.horizontalCenterOffset: (tuningBay.width + width)/2
                    - socketPaintRight + resultSlider.insetOuterOverhang
                interactive: bay.enabled && bay.deckHost.transportMode === "mpd"
                    && bay.deckHost.browseItems.length > 0 && !bay.controller.busy
                onStepped: function(horizontal, vertical) {
                    if (!interactive) return
                    if (vertical) bay.deckHost.highlightRow(bay.deckHost.browseIndex + vertical)
                    if (horizontal) bay.deckHost.navigationZone = Math.max(0, Math.min(2, bay.deckHost.navigationZone + horizontal))
                }
                onRotated: function(steps) {
                    if (interactive) bay.deckHost.tuneToGroup(Math.max(0, Math.min(bay.deckHost.tuningGroups.length - 1, bay.deckHost.tuningGroup + steps)))
                }
                onFlicked: function(x, y) {
                    if (interactive && Math.abs(y) > Math.abs(x)) {
                        const last = bay.deckHost.browseItems.length - 1
                        const target = bay.deckHost.browseIndex + (y > 0 ? 5 : -5)
                        bay.deckHost.highlightRow(Math.max(0, Math.min(last, target)))
                    }
                }
                onSelectionRequested: if (interactive) bay.deckHost.selectHighlighted()
            }
        }
    }
}
