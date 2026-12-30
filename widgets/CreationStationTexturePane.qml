import QtQuick
import "../components"

// Texture creation-path navigation. Stable catalog and import panels are
// peers of the method editor; neither is owned by the Build loader.
Item {
    id: pane
    objectName: "creationStationMagickTextureSections"
    required property var draft
    required property var canvasDraft
    property var archiveOwner:null
    signal materialOpenRequested(var ref,string action)
    required property var modes
    required property string selectedModeId
    signal modeRequested(string modeId)
    readonly property bool wideCatalog:width>=720
    readonly property Item compactSlot:!wideCatalog ? buildLoader.item?.compactCatalogSlot ?? null : null
    property real compactCatalogWidth:224
    function rememberCompactCatalogWidth() {
        if(compactSlot&&compactSlot.width>0)compactCatalogWidth=compactSlot.width;
    }
    onCompactSlotChanged:rememberCompactCatalogWidth()
    Connections {
        target:pane.compactSlot
        function onWidthChanged(){pane.rememberCompactCatalogWidth()}
    }

    Flickable {
        id: rail
        objectName: "creationStationTextureModeRail"
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: Math.min(28, pane.height)
        contentWidth: Math.max(width, pane.modes.length*78 + row.spacing*(pane.modes.length-1))
        contentHeight: height
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.HorizontalFlick
        interactive: contentWidth > width
        clip: interactive
        Row {
            id: row
            width: rail.contentWidth
            height: rail.height
            spacing: 5
            Repeater {
                model: pane.modes
                ModeButton {
                    required property var modelData
                    objectName: "creationStationTextureMode_" + modelData.id
                    width: (row.width-row.spacing*(pane.modes.length-1))/pane.modes.length
                    height: rail.height
                    textOnly: true
                    labelText: modelData.label
                    labelFontSize: 10
                    bordered: false
                    selected: pane.selectedModeId === modelData.id
                    activeFocusOnTab: visible && enabled
                    keyboardActive: activeFocus
                    keyboardSelected: activeFocus
                    Accessible.name: modelData.label
                    function revealSelectedMode() {
                        if (x < rail.contentX) rail.contentX = x;
                        else if (x + width > rail.contentX + rail.width)
                            rail.contentX = x + width - rail.width;
                    }
                    onActiveFocusChanged:if(activeFocus)revealSelectedMode()
                    onSelectedChanged:if(selected)revealSelectedMode()
                    Keys.onReturnPressed: pane.modeRequested(modelData.id)
                    Keys.onSpacePressed: pane.modeRequested(modelData.id)
                    onTriggered: pane.modeRequested(modelData.id)
                }
            }
        }
    }
    Item {
        id:sections
        objectName: "creationStationTextureSection_" + pane.selectedModeId
        anchors.top: rail.bottom
        anchors.topMargin: 8
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        CreationStationMaterialCatalog {
            id:catalog
            // QObject custody stays with sections. The compact Build slot
            // is only a visual parent; switching methods reseats this same
            // list, never creating a second MaterialCatalog or resetting it.
            parent:pane.compactSlot||sections
            x:pane.wideCatalog||pane.compactSlot?0:10
            y:pane.wideCatalog||pane.compactSlot?0:6
            z:2
            width:pane.wideCatalog?136:(pane.compactSlot?pane.compactSlot.width:pane.compactCatalogWidth)
            height:pane.wideCatalog?sections.height:implicitHeight
            draft:pane.draft
            owner:pane.archiveOwner
            onOpenRequested:(ref,action)=>pane.materialOpenRequested(ref,action)
            verticalCatalog:pane.wideCatalog
        }
        CreationStationTextureImport {
            id:importPanel
            anchors.top:parent.top;anchors.bottom:parent.bottom;anchors.right:parent.right
            width:Math.max(132,Math.min(164,pane.width*.18))
            draft:pane.draft
        }
        Item {
            id:editorHost
            objectName:"creationStationTextureEditorHost"
            x:pane.wideCatalog?catalog.width+8:0
            y:0
            width:Math.max(0,importPanel.x-8-x)
            height:Math.max(0,sections.height-y)
            Item {
                objectName:"creationStationTextureContent_"+pane.selectedModeId
                anchors.fill:parent
                readonly property string modeId:pane.selectedModeId
            }
            Loader {
                id:buildLoader
                anchors.fill:parent
                active:pane.selectedModeId==="build"&&pane.draft!==null
                sourceComponent:CreationStationTextureBuild {
                    draft:pane.draft;canvasDraft:pane.canvasDraft
                    compactCatalogHeight:pane.wideCatalog?0:catalog.implicitHeight
                }
            }
        }
    }
}
