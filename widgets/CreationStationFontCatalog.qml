import QtQuick
import "../components"

// Existing Qt font inventory plus explicit session-local imported font preview.
// No filesystem scan, installation or global application font change.
Item {
    id: catalog
    objectName: "creationStationFontCatalog"
    required property var draft
    property string selectedFamily: ""
    property bool lookActive: false
    property string targetLabel:""
    property var archiveOwner:null
    property var typographySession:null
    property bool savedView:false
    readonly property bool savedCompact:savedView&&width<420
    Connections {
        target:catalog.typographySession
        function onBoundChanged(){if(catalog.typographySession.bound)catalog.savedView=false;}
    }
    signal familySelected(string family)

    // One inventory query per admitted Fonts pane, not a poll or per-row query.
    readonly property var installedFamilies: draft.originalFamilies
    readonly property var familyRows: {
        const names = Array.from(new Set(installedFamilies.filter(name =>
            typeof name === "string" && name.length > 0)));
        names.sort((left, right) => left.localeCompare(right));
        return [""].concat(names);
    }
    readonly property string defaultFamily: systemFontInfo.family
    readonly property string previewFamily: draft.importedActive ? draft.importedFamily : familyRows.indexOf(selectedFamily) >= 0
        ? selectedFamily : ""
    readonly property string sampleText: "Aa Bb Cc Dd 0123456789 // Quick fox"

    // FontInfo reports the resolved default/match, not a guessed family name.
    FontInfo { id: systemFontInfo }
    FontInfo {
        id: previewInfo
        font: sample.font
    }
    function selectFamily(family) {
        if (typeof family !== "string" || familyRows.indexOf(family) < 0)
            return false;
        if(typographySession?.historyEligible)return typographySession.chooseFamily(family,value=>catalog.familySelected(value));
        draft.endImportedPreview();
        if (family !== selectedFamily)
            familySelected(family);
        return true;
    }

    CreationStationFontControls {
        id: fontControls
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: fontHistory.visible?fontHistory.left:parent.right;anchors.rightMargin:fontHistory.visible?3:0
        height: Math.min(25, catalog.height)
        draft: catalog.draft
        authoringSession:catalog.typographySession
    }

    CreationStationEditorHistoryButtons {
        id:fontHistory;owner:catalog.typographySession;visible:catalog.typographySession?.historyEligible===true
        namePrefix:"creationStationFontHistory";anchors.top:parent.top;anchors.right:parent.right;height:fontControls.height
    }
    SectionFrame {
        id: listSection
        objectName:"creationStationFontCatalogSection"
        inset:3;fillColor:Colors.black;fillOpacity:.45
        borderColor:Colors.white;borderOpacity:.35;borderWidth:1
        anchors.left: parent.left
        anchors.top: fontControls.bottom
        anchors.topMargin: 5
        anchors.bottom: parent.bottom
        width: catalog.savedCompact?parent.width:Math.max(0, Math.floor((parent.width-importSection.width-12)*0.47))

        Row {
            id:catalogTabs
            anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right
            height:visible?20:0;spacing:3
            visible:!!catalog.typographySession&&!catalog.typographySession.bound
            ModeButton {width:(parent.width-3)/2;height:20;textOnly:true;labelText:"Installed";labelFontSize:9
                selected:!catalog.savedView;onTriggered:catalog.savedView=false}
            ModeButton {objectName:"creationStationFontSavedTab";width:(parent.width-3)/2;height:20;textOnly:true;labelText:"Saved";labelFontSize:9
                selected:catalog.savedView;onTriggered:catalog.savedView=true}
        }
        GohuText {
            id: listHeading
            visible:!catalog.savedView
            anchors.top: catalogTabs.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            text: catalog.draft.headingOnly?"HEADING // "+catalog.targetLabel:"CATALOG // "+(catalog.familyRows.length-1)+" LOCAL"
            textFormat: Text.PlainText
            color: Colors.white
            font.pixelSize: 9
            height:13
            elide: Text.ElideRight
        }
        ListView {
            id: familyList
            visible:!catalog.savedView
            objectName: "creationStationFontList"
            anchors.top: listHeading.bottom
            anchors.topMargin: 2
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.rightMargin: scrollRail.reservedExtent + 3
            anchors.bottom: parent.bottom
            clip: true
            spacing: 2
            model: catalog.familyRows
            currentIndex: catalog.familyRows.indexOf(catalog.previewFamily)
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height
            keyNavigationEnabled: false
            Component.onCompleted: if (currentIndex >= 0)
                positionViewAtIndex(currentIndex, ListView.Contain)
            delegate: ModeButton {
                required property string modelData
                required property int index
                objectName: "creationStationFontRow_" + index
                width: familyList.width
                height: 24
                textOnly:true;bordered:false;labelFontSize:10
                labelText: modelData === ""
                    ? "System default" + (catalog.defaultFamily ? " // " + catalog.defaultFamily : "")
                    : modelData
                // Local font names are data, not rich-text instructions.
                labelTextFormatter: value => String(value).replace(/&/g, "&amp;")
                    .replace(/</g, "&lt;").replace(/>/g, "&gt;")
                selected: catalog.previewFamily === modelData
                activeFocusOnTab: visible && enabled
                keyboardActive:activeFocus;keyboardSelected:activeFocus
                Accessible.name: labelText
                onActiveFocusChanged: if (activeFocus)
                    familyList.positionViewAtIndex(index, ListView.Contain)
                Keys.onReturnPressed: catalog.selectFamily(modelData)
                Keys.onSpacePressed: catalog.selectFamily(modelData)
                onTriggered:{forceActiveFocus();catalog.selectFamily(modelData)}
                // Rows forward wheel gestures to the
                // same NeonScrollBar policy used by the actual thumb/track.
                onWheel: wheel => scrollRail.handleWheel(wheel)
            }
        }
        NeonScrollBar {
            id: scrollRail
            objectName: "creationStationFontScrollRail"
            flickable: familyList
            accountForContentOrigin: true
            geometryMode: "viewport"
            mountingParent:catalog
            x:listSection.x+listSection.leftInset+familyList.x+familyList.width+3
            y:listSection.y+listSection.topInset+familyList.y
            height:familyList.height
            preserveDragOffset:true
            protectHandleDragFromAncestor:true
            handleStyle:"star"
            railColor: Colors.cyan
            handleColor: Colors.magenta
            handleBorderColor: Colors.magenta
            visible:!catalog.savedView&&scrollable
        }
        Loader {
            anchors.top:catalogTabs.bottom;anchors.topMargin:3;anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom
            active:catalog.savedView&&!!catalog.typographySession&&!catalog.typographySession.bound
            sourceComponent:CreationStationTypographyCatalog {owner:catalog.archiveOwner;session:catalog.typographySession}
        }
    }

    // Same white core and Prism spectrum as the shared Projector-family
    // header divider, rotated for this vertical content split. Compact glow
    // keeps the catalog's existing 12px separation clear for interaction.
    Rectangle {
        id: splitDivider
        objectName: "creationStationFontDivider"
        visible:!catalog.savedCompact
        x: listSection.width + 6
        anchors.top: listSection.top
        anchors.bottom: parent.bottom
        width: 1
        color: Colors.white
        PrismBorderGlow {
            objectName: "creationStationFontDividerGlow"
            anchors.centerIn: parent
            width: splitDivider.height
            height: splitDivider.width
            rotation: 90
            divider: true
            compact: true
        }
    }

    Item {
        id: previewSection
        objectName: "creationStationFontPreview"
        visible:!catalog.savedCompact
        anchors.left: listSection.right
        anchors.leftMargin: 12
        anchors.right: importSection.left
        anchors.rightMargin: 6
        anchors.top: listSection.top
        anchors.bottom: parent.bottom
        clip: true
        GohuText {
            id: previewHeading
            objectName: "creationStationFontPreviewHeading"
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            text: catalog.draft.importedActive ? catalog.previewFamily + " // LOCAL PREVIEW" : catalog.lookActive && catalog.selectedFamily && catalog.previewFamily===""
                ? catalog.selectedFamily + " // UNAVAILABLE; QT FALLBACK"
                : catalog.previewFamily === "" ? "System default" : catalog.previewFamily
            textFormat: Text.PlainText
            color: Colors.white
            font.pixelSize: 10
            elide: Text.ElideRight
        }
        GohuText {
            id: resolvedHeading
            objectName: "creationStationFontResolvedFamily"
            anchors.top: previewHeading.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            text: "Qt match // " + previewInfo.family
                + (catalog.draft.bold || catalog.draft.italic
                    ? " // "+(previewInfo.bold?"Bold":"Regular")+(previewInfo.italic?" Italic":" Upright")
                        + ((previewInfo.bold!==catalog.draft.bold || previewInfo.italic!==catalog.draft.italic)?" (fallback)":"") : "")
            textFormat: Text.PlainText
            color: Colors.cyan
            font.pixelSize: 9
            elide: Text.ElideRight
        }
        // Both samples query the exact same chosen family, but only the
        // lower sample uses Post Apollo's existing spectral text effect.
        // No selectable or installed theme effect profile is changed here.
        Flickable {
            id: samples
            anchors.top: resolvedHeading.bottom
            anchors.topMargin: 3
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            readonly property int sampleSize: catalog.draft.size
            contentWidth: width
            contentHeight: Math.max(height, catalog.draft.headingOnly?sampleSize+5:2*(sampleSize+5)+3)
            interactive: contentHeight>height
            boundsBehavior: Flickable.StopAtBounds
            flickableDirection: Flickable.VerticalFlick
            clip: true

            Item {
                id: plainRow
                y: 0
                width: samples.width
                height: Math.max(0,catalog.draft.headingOnly?samples.contentHeight:(samples.contentHeight-3)/2)
                GohuText {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    width: 47
                    text: catalog.draft.headingOnly?"Heading":"Plain"
                    color: Colors.white
                    font.pixelSize: 9
                }
                Text {
                    id: sample
                    objectName: "creationStationFontSample"
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    anchors.left: parent.left
                    anchors.leftMargin: 51
                    anchors.right: parent.right
                    text: catalog.sampleText
                    textFormat: Text.PlainText
                    color: catalog.draft.plainColor
                    font.bold: catalog.draft.bold
                    font.italic: catalog.draft.italic
                    font.family: catalog.previewFamily === "" ? systemFontInfo.font.family : catalog.previewFamily
                    font.pixelSize: samples.sampleSize
                    elide: Text.ElideRight
                    verticalAlignment: Text.AlignVCenter
                    horizontalAlignment: Text.AlignLeft
                }
            }
            Item {
                id: effectsRow
                visible:!catalog.draft.headingOnly
                y: plainRow.height+3
                width: samples.width
                height: plainRow.height
                GohuText {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    width: 47
                    text: catalog.lookActive ? "FX demo" : "Effects"
                    color: Colors.cyan
                    font.pixelSize: 9
                }
                PrismTextGlow {
                    objectName: "creationStationFontEffectsGlow"
                    labelItem: effectsSample
                    strength: catalog.draft.glow/100
                    solidColorEnabled: catalog.draft.solidGlow
                    solidColor: catalog.draft.chosenGlowColor
                }
                GohuText {
                    id: effectsSample
                    objectName: "creationStationFontEffectsSample"
                    anchors.fill: parent
                    anchors.leftMargin: 51
                    text: catalog.sampleText
                    textFormat: Text.PlainText
                    color: catalog.draft.effectsColor
                    font.bold: sample.font.bold
                    font.italic: sample.font.italic
                    font.family: sample.font.family
                    font.pixelSize: sample.font.pixelSize
                    elide: Text.ElideRight
                    verticalAlignment: Text.AlignVCenter
                    horizontalAlignment: Text.AlignLeft
                }
            }
        }
    }
    CreationStationFontImport {
        id:importSection
        visible:!catalog.draft.headingOnly&&!catalog.savedView;enabled:visible
        anchors.top:listSection.top;anchors.bottom:parent.bottom;anchors.right:parent.right
        width:visible?Math.min(155,Math.floor(catalog.width*.30)):0
        draft:catalog.draft
    }
}
