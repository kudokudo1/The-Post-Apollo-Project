import QtQuick
import "../components"

// Built-in source references and procedural starting recipes are immutable.
// Choosing one explicitly copies its parameters into the current draft.
SectionFrame {
    id: catalog
    objectName:"creationStationMaterialCatalog"
    required property var draft
    property bool verticalCatalog:true
    // One actual 24px row plus title, source, padding and independent
    // horizontal rail clearance. The narrow preview owns this height.
    implicitHeight: verticalCatalog?245:2*inset+title.implicitHeight+sourceLabel.height+5+24+catalogRail.reservedExtent+2
    inset:5;fillColor:Colors.black;fillOpacity:.4
    borderColor:Colors.white;borderOpacity:.35;borderWidth:1
    GohuText {
        id:title
        anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right
        text:"MATERIAL CATALOG // COPY"
        color:Colors.white;font.pixelSize:9
        elide:Text.ElideRight
    }
    GohuText {
        id:sourceLabel
        objectName:"creationStationMaterialCatalogSource"
        anchors.bottom:parent.bottom;anchors.left:parent.left;anchors.right:parent.right
        height:catalog.verticalCatalog?35:10
        text:catalog.draft.originPreset ? (catalog.draft.selectedPresetId===""?"EDITED COPY // ":"SOURCE // ")+catalog.draft.originPreset.source : "EDITABLE RECIPE"
        color:Colors.cyan;font.pixelSize:8
        wrapMode:catalog.verticalCatalog?Text.WordWrap:Text.NoWrap
        elide:Text.ElideRight
    }
    Item {
        id:listHost
        objectName:"creationStationMaterialCatalogViewportHost"
        anchors.top:title.bottom;anchors.topMargin:2
        anchors.bottom:sourceLabel.top;anchors.bottomMargin:3
        anchors.left:parent.left;anchors.right:parent.right
    ListView {
        id:catalogList
        objectName:"creationStationMaterialCatalogScroll"
        anchors.fill:parent
        anchors.rightMargin:catalog.verticalCatalog?catalogRail.reservedExtent+2:0
        anchors.bottomMargin:catalog.verticalCatalog?0:catalogRail.reservedExtent+2
        orientation:catalog.verticalCatalog?ListView.Vertical:ListView.Horizontal
        boundsBehavior:Flickable.StopAtBounds
        clip:true;spacing:2
        model:catalog.draft.presets
        function reveal(index){positionViewAtIndex(index,ListView.Contain)}
        delegate:ModeButton {
            required property int index
            required property var modelData
            objectName:"creationStationTexturePreset_"+modelData.id
            width:catalog.verticalCatalog?catalogList.width:Math.max(108,Math.min(150,catalogList.width*.42))
            height:24;textOnly:true;bordered:false;labelFontSize:10
            labelText:modelData.label
            selected:catalog.draft.selectedPresetId===modelData.id
            Accessible.name:"Copy "+modelData.label+" // "+modelData.source
            activeFocusOnTab:visible&&enabled
            keyboardActive:activeFocus;keyboardSelected:activeFocus
            onActiveFocusChanged:if(activeFocus)catalogList.reveal(index)
            Keys.onReturnPressed:catalog.draft.loadPreset(modelData.id)
            Keys.onSpacePressed:catalog.draft.loadPreset(modelData.id)
            onTriggered:catalog.draft.loadPreset(modelData.id)
            onWheel:wheel=>catalogRail.handleWheel(wheel)
        }
        MouseArea {
            x:catalogList.contentX;y:catalogList.contentY
            width:catalogList.width;height:catalogList.height;z:10
            acceptedButtons:Qt.NoButton;scrollGestureEnabled:true
            enabled:!catalog.verticalCatalog&&catalogRail.scrollable
            onWheel:wheel=>catalogRail.handleWheel(wheel)
        }
    }
    NeonScrollBar {
        id:catalogRail
        flickable:catalogList
        objectName:"creationStationMaterialCatalogScrollbar"
        orientation:catalog.verticalCatalog?Qt.Vertical:Qt.Horizontal
        horizontalWheelMode:"convert"
        geometryMode:"box";geometryHost:listHost
        handleStyle:catalog.verticalCatalog?"star":"bar"
        barAreaWidth:6;barHandleWidth:5;railWidth:2
        railColor:Colors.cyan;handleColor:Colors.magenta
        visible:scrollable
    }
    }
}
