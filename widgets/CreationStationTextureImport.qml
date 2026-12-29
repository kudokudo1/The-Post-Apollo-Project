import QtQuick
import "../components"

SectionFrame {
    id:panel
    objectName:"creationStationTextureImportPanel"
    required property var draft
    property bool picking:false
    readonly property bool raster:draft?.importType==="2d"
    inset:4;fillColor:Colors.black;fillOpacity:.45
    borderColor:Colors.white;borderOpacity:.35;borderWidth:1
    Component.onDestruction:if(picking&&draft)draft.importNotice="SELECTION CANCELLED"
    function chooseTexture() {
        if(picking||!raster||!draft)return false;
        picking=true;draft.importNotice="SELECT ONE LOCAL IMAGE";return true;
    }
    function settle(code,payload) {
        if(!picking)return;
        picking=false;
        if(!draft)return;
        if(code===1){draft.importNotice=draft.importedTexture?"SELECTION CANCELLED // KEPT":"SELECTION CANCELLED";return;}
        if(code!==0){draft.importNotice=code===65?"INVALID TEXTURE // KEPT":code===78?"PILLOW UNAVAILABLE":"PICKER UNAVAILABLE";return;}
        try {
            const value=JSON.parse(payload);
            if(!draft.acceptTextureImport(value))draft.importNotice="INVALID RECEIPT // KEPT";
        } catch(_) {draft.importNotice="INVALID RECEIPT // KEPT";}
    }
    Loader {
        id:picker;active:panel.picking;source:"CreationStationTextureReader.qml"
        onStatusChanged:if(status===Loader.Error&&panel.picking)Qt.callLater(()=>panel.settle(69,""))
    }
    Connections {target:picker.item;ignoreUnknownSignals:true
        function onCompleted(code,payload){Qt.callLater(()=>panel.settle(code,payload))}
    }
    Flickable {
        id:scroll
        objectName:"creationStationTextureImportScroll"
        anchors.fill:parent;anchors.rightMargin:scrollRail.reservedExtent+2
        contentWidth:width;contentHeight:Math.max(height,158)
        boundsBehavior:Flickable.StopAtBounds;interactive:contentHeight>height;clip:true
        Item {
            width:scroll.width;height:scroll.contentHeight
            GohuText {
                id:title
                anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right;height:12
                text:"TEXTURE // IMPORT";color:Colors.white;font.pixelSize:9;elide:Text.ElideRight
            }
            Row {
                id:types
                anchors.top:title.bottom;anchors.topMargin:3;anchors.left:parent.left;anchors.right:parent.right
                height:24;spacing:3
                Repeater {
                    model:[{id:"2d",label:"2D IMAGE"},{id:"3d",label:"3D ASSET"}]
                    ModeButton {
                        required property var modelData
                        objectName:"creationStationTextureImportType_"+modelData.id
                        width:(types.width-types.spacing)/2;height:types.height
                        labelText:modelData.label;labelFontSize:8;textOnly:true;bordered:false
                        selected:panel.draft?.importType===modelData.id;enabled:!panel.picking&&!!panel.draft
                        Accessible.name:modelData.label+" import type"
                        activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                        Keys.onReturnPressed:panel.draft.selectImportType(modelData.id)
                        Keys.onSpacePressed:panel.draft.selectImportType(modelData.id)
                        onTriggered:panel.draft.selectImportType(modelData.id)
                    }
                }
            }
            Item {
                id:viewport
                anchors.top:types.bottom;anchors.topMargin:3;anchors.bottom:details.top;anchors.bottomMargin:3
                anchors.left:parent.left;anchors.right:parent.right;clip:true
                Image {
                    id:preview
                    objectName:"creationStationImportedTexturePreview"
                    anchors.fill:parent;fillMode:Image.PreserveAspectFit;smooth:true;cache:false
                    source:panel.raster&&panel.draft?.importedTexture?"data:image/png;base64,"+panel.draft.importedTexture.png:""
                    visible:panel.raster&&!!panel.draft?.importedTexture
                }
                GohuText {
                    anchors.fill:parent;anchors.margins:2
                    visible:!panel.raster||!panel.draft?.importedTexture||preview.status===Image.Error
                    text:!panel.raster?"3D FILE IMPORT\nNOT CONNECTED\nNO SUPPORTED MESH FORMATS":preview.status===Image.Error?"PREVIEW UNAVAILABLE":"PNG / JPEG / WEBP\nLOCAL 2D PREVIEW"
                    textFormat:Text.PlainText;wrapMode:Text.WordWrap;color:Colors.cyan;font.pixelSize:9
                    horizontalAlignment:Text.AlignHCenter;verticalAlignment:Text.AlignVCenter
                }
            }
            GohuText {
                id:details
                anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:notice.top;anchors.bottomMargin:2
                height:22;wrapMode:Text.WordWrap;textFormat:Text.PlainText;clip:true
                text:panel.raster?panel.draft?.importedTexture?"PREVIEW "+panel.draft.importedTexture.preview.width+" × "+panel.draft.importedTexture.preview.height+" // NOT A RECIPE LAYER":"SESSION PREVIEW ONLY // NO APPLY OR SAVE":"PROCEDURAL 3D RELIEF EXISTS IN BUILD; NO FILE READER"
                color:Colors.cyan;font.pixelSize:8
            }
            GohuText {
                id:notice
                objectName:"creationStationTextureImportNotice"
                anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:buttons.top;anchors.bottomMargin:2
                height:12;text:panel.raster?(panel.draft?.importNotice??""):"3D IMPORT UNAVAILABLE"
                color:Colors.cyan;font.pixelSize:8;elide:Text.ElideRight;textFormat:Text.PlainText
            }
            Row {
                id:buttons
                anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom
                height:23;spacing:3
                ModeButton {
                    objectName:"creationStationTextureImportChoose"
                    width:(buttons.width-buttons.spacing)/2;height:buttons.height;textOnly:true;bordered:false
                    labelText:"IMPORT";labelFontSize:8;enabled:panel.raster&&!panel.picking&&!!panel.draft
                    Accessible.name:"Choose one local 2D image texture"
                    activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                    Keys.onReturnPressed:panel.chooseTexture();Keys.onSpacePressed:panel.chooseTexture()
                    onTriggered:panel.chooseTexture()
                }
                ModeButton {
                    objectName:"creationStationTextureImportClear"
                    width:(buttons.width-buttons.spacing)/2;height:buttons.height;textOnly:true;bordered:false
                    labelText:"CLEAR";labelFontSize:8;enabled:panel.raster&&!panel.picking&&!!panel.draft?.importedTexture
                    Accessible.name:"Clear session texture image preview"
                    activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                    Keys.onReturnPressed:panel.draft.clearTextureImport();Keys.onSpacePressed:panel.draft.clearTextureImport()
                    onTriggered:panel.draft.clearTextureImport()
                }
            }
        }
    }
    NeonScrollBar {
        id:scrollRail
        objectName:"creationStationTextureImportScrollbar"
        flickable:scroll;geometryHost:panel.contentItem;geometryMode:"viewport"
        handleStyle:"star";railColor:Colors.cyan;handleColor:Colors.magenta
        visible:scrollable
    }
}
