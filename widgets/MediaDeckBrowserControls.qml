import QtQuick
import QtQuick.Shapes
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

    Item {
        id: searchRow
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
            anchors { right: parent.right; top: parent.top }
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


        // Physical reveal outside the input's unchanged inner magenta rim.
        Shape {
            id: searchCut
            objectName: "mediaDeckOuterSearchBevel"
            anchors.fill: queryBezel
            anchors.margins: -3
            opacity: bay.decorationOpacity
            readonly property color shade: Qt.darker(bay.plasticMaterial.recess, 2.35)
            ShapePath {
                strokeWidth: -1
                fillColor: searchCut.shade
                startX: 0; startY: 0
                PathLine { x: searchCut.width; y: 0 }
                PathLine { x: searchCut.width - 3; y: 3 }
                PathLine { x: 3; y: 3 }
                PathLine { x: 3; y: searchCut.height - 3 }
                PathLine { x: 0; y: searchCut.height }
                PathLine { x: 0; y: 0 }
            }
            ShapePath {
                strokeWidth: -1
                fillColor: Qt.alpha(bay.plasticMaterial.highlight, 0.38)
                startX: searchCut.width; startY: 0
                PathLine { x: searchCut.width; y: searchCut.height }
                PathLine { x: 0; y: searchCut.height }
                PathLine { x: 3; y: searchCut.height - 3 }
                PathLine { x: searchCut.width - 3; y: searchCut.height - 3 }
                PathLine { x: searchCut.width - 3; y: 3 }
                PathLine { x: searchCut.width; y: 0 }
            }
        }

        // Engrave the magenta line into the outside lip. It is paint
        // only: the search field keeps its original position and hit area.
        Shape {
            id: searchLip
            objectName: "mediaDeckSearchOuterMagentaLip"
            anchors.fill: searchCut
            anchors.margins: -1
            opacity: bay.decorationOpacity
            readonly property int activeWidth: searchInput.activeFocus ? 2 : 1
            readonly property var outline: [
                Qt.point(0, 0), Qt.point(width, 0), Qt.point(width, height),
                Qt.point(0, height), Qt.point(0, 0)
            ]
            ShapePath {
                strokeWidth: searchLip.activeWidth + 2
                strokeColor: Qt.darker(bay.plasticMaterial.recess, 2.35)
                fillColor: "transparent"
                joinStyle: ShapePath.MiterJoin
                PathPolyline { path: searchLip.outline }
            }
            ShapePath {
                strokeWidth: searchLip.activeWidth
                strokeColor: Colors.magenta
                fillColor: "transparent"
                joinStyle: ShapePath.MiterJoin
                PathPolyline { path: searchLip.outline }
            }
        }

        Rectangle {
            id: queryBezel
            objectName: "mediaDeckSearchBezel"
            opacity: bay.decorationOpacity
            anchors {
                left: searchKey.right; right: sourceKey.left
                top: parent.top; bottom: parent.bottom
                leftMargin: 7; rightMargin: 7
            }
            color: bay.plasticMaterial.recess
            radius: 2
            border.width: 0

            PlasticControlRecess {
                objectName: "mediaDeckSearchPlasticRecess"
                anchors.fill: parent
                anchors.margins: searchLip.activeWidth
                material: bay.plasticMaterial
            }

            TextInput {
                id: searchInput
                objectName: "mediaDeckSearchInput"
                anchors { fill: parent; leftMargin: 7; rightMargin: 7; topMargin: 6; bottomMargin: 5 }
                color: Colors.magenta
                selectionColor: Colors.magenta
                selectedTextColor: Colors.black
                cursorDelegate: Rectangle {
                    width: 2
                    height: Math.max(12, searchInput.cursorRectangle.height)
                    color: Colors.orange
                }
                font.pixelSize: 12
                clip: true
                activeFocusOnTab: true
                readOnly: bay.deckHost.catalogSource === "direct-stream"
                onAccepted: bay.deckHost.searchLibrary()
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
            anchors { left: parent.left; top: parent.top }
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
            insetPlastic: bay.plasticMaterial
            opacity: bay.decorationOpacity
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

        // Smaller horizontal encoder: SOURCE / RESULTS / NOW.
        Item {
            width: 110
            height: navigationRig.height
            // Availability turns off the lamps, not the molded hardware.
            SelectorDial {
                id: navigationDial
                fixedBackplateColor: tuningJoystick.backplateColor
                objectName: "mediaDeckNavigationDial"
                anchors.centerIn: parent
                scale: 0.77
                labelText: "HORIZONTAL"
                options: ["SOURCE", "RESULTS", "NOW"]
                currentIndex: bay.deckHost.navigationZone
                interactive: bay.enabled && bay.deckHost.transportMode === "mpd" && options.length > 1
                accentColor: Colors.cyan
                markerColor: Colors.orange
                onSelectionRequested: function(index, value) {
                    if (interactive) bay.deckHost.navigationZone = index;
                }
            }
        }

        // Ordinary action buttons between the small encoder and the tuner.
        Column {
            id: mediaActionColumn
            width: Math.max(90, navigationRig.width - 40 - 110 - 150
                                - 3 * navigationRig.spacing)
            height: navigationRig.height
            spacing: 6

            ActionButton {
                idleFillColor: bay.plasticMaterial.base
                moldedInkStates: bay.moldedKeys
                plasticMaterial: bay.moldedKeys ? ({
                    base: idleFillColor, edge: idleBorderColor,
                    highlight: bay.plasticMaterial.highlight, recess: bay.plasticMaterial.recess
                    }) : null
                idleBorderColor: bay.plasticMaterial.edge
                width: parent.width; height: 42
                label: "SELECT"
                objectName: "mediaDeckBrowserSelectKey"
                labelPixelSize: 12
                available: (!bay.moldedKeys || bay.enabled) && !!bay.deckHost.highlightedItem && !bay.controller.busy
                           && bay.deckHost.transportMode === "mpd"
                onClicked: bay.deckHost.selectHighlighted()
            }
            ActionButton {
                idleFillColor: bay.plasticMaterial.base
                moldedInkStates: bay.moldedKeys
                plasticMaterial: bay.moldedKeys ? ({
                    base: idleFillColor, edge: idleBorderColor,
                    highlight: bay.plasticMaterial.highlight, recess: bay.plasticMaterial.recess
                    }) : null
                idleBorderColor: bay.plasticMaterial.edge
                width: parent.width; height: 42
                label: "ENTER"
                labelPixelSize: 12
                available: (!bay.moldedKeys || bay.enabled) && !bay.controller.busy && bay.deckHost.transportMode === "mpd"
                onClicked: bay.deckHost.enterHighlighted()
            }
            ActionButton {
                idleFillColor: bay.plasticMaterial.base
                moldedInkStates: bay.moldedKeys
                plasticMaterial: bay.moldedKeys ? ({
                    base: idleFillColor, edge: idleBorderColor,
                    highlight: bay.plasticMaterial.highlight, recess: bay.plasticMaterial.recess
                    }) : null
                idleBorderColor: bay.plasticMaterial.edge
                width: parent.width; height: 42
                label: "LOAD"
                labelPixelSize: 12
                available: (!bay.moldedKeys || bay.enabled) && !!bay.controller.selection
                           && (bay.controller.selection.source === "local-mpd"
                               || bay.controller.selection.source === "direct-stream"
                               || bay.controller.selection.source === "radio-browser")
                           && !bay.controller.busy
                           && bay.deckHost.transportMode === "mpd"
                onClicked: bay.deckHost.loadStaged()
            }
            ActionButton {
                idleFillColor: bay.plasticMaterial.base
                moldedInkStates: bay.moldedKeys
                plasticMaterial: bay.moldedKeys ? ({
                    base: idleFillColor, edge: idleBorderColor,
                    highlight: bay.plasticMaterial.highlight, recess: bay.plasticMaterial.recess
                    }) : null
                idleBorderColor: bay.plasticMaterial.edge
                width: parent.width
                height: 16
                visible: bay.deckHost.catalogSource === "radio-browser"
                label: "NEXT 50"
                labelPixelSize: 9
                available: (!bay.moldedKeys || bay.enabled) && !!bay.deckHost.nextBrowseCursor && !bay.controller.busy
                onClicked: bay.deckHost.nextRadioPage()
            }
            GohuText {
                width: parent.width
                visible: bay.deckHost.catalogSource !== "radio-browser"
                horizontalAlignment: Text.AlignHCenter
                opacity: bay.decorationOpacity
                text: "SHIFT / SELECT"
                color: Colors.orange
                font.pixelSize: 9
            }
        }

        // Larger tuning encoder at the right end of the control bay.
        Item {
            width: 150
            height: navigationRig.height
            // Availability turns off the lamps, not the molded hardware.
            SelectorJoystick {
                id: tuningJoystick
                objectName: "mediaDeckTuningJoystick"
                exposedGrabOutline: true
                anchors.centerIn: parent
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
