import QtQuick
import "../components"

Item {
    id:panel
    objectName:"creationStationIconCatalog"
    required property var draft
    property bool capturedLook:false
    property bool picking:false
    Component.onDestruction:if(picking&&draft)draft.importNotice="SELECTION CANCELLED"
    function choose(){
        if(picking||!draft)return false;
        picking=true;draft.importNotice="SELECT ONE LOCAL PNG";return true;
    }
    function settle(code,payload){
        if(!picking)return;
        picking=false;
        if(!draft)return;
        if(code===1){draft.importNotice=draft.importedIcon?"SELECTION CANCELLED // KEPT":"SELECTION CANCELLED";return;}
        if(code!==0){draft.importNotice=code===65?"INVALID PNG // KEPT":code===78?"PILLOW UNAVAILABLE":"PICKER UNAVAILABLE";return;}
        try{
            if(!draft.acceptImport(JSON.parse(payload)))draft.importNotice="INVALID RECEIPT // KEPT";
        }catch(_){draft.importNotice="INVALID RECEIPT // KEPT";}
    }
    Loader {
        id:reader;active:panel.picking;source:"CreationStationIconReader.qml"
        onStatusChanged:if(status===Loader.Error&&panel.picking)Qt.callLater(()=>panel.settle(69,""))
    }
    Connections {target:reader.item;ignoreUnknownSignals:true
        function onCompleted(code,payload){Qt.callLater(()=>panel.settle(code,payload))}
    }
    GohuText {
        id:scopeNote
        anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right
        height:panel.capturedLook?15:0;visible:panel.capturedLook
        text:"LOCAL RESOURCE PREVIEW // CAPTURED ICON EDITING NOT CONNECTED"
        color:Colors.cyan;font.pixelSize:9;elide:Text.ElideRight
    }
    Row {
        id:layout
        anchors.top:scopeNote.bottom;anchors.bottom:parent.bottom
        anchors.left:parent.left;anchors.right:parent.right;spacing:6
        SectionFrame {
            id:catalog
            objectName:"creationStationIconListPanel"
            width:Math.floor((layout.width-2*layout.spacing)*.34);height:parent.height
            inset:4;fillColor:Colors.black;fillOpacity:.35;borderColor:Colors.white;borderOpacity:.35;borderWidth:1
            GohuText {
                id:heading
                anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right;height:14
                text:"ICONS // "+panel.draft.catalog.length+" BUNDLED";color:Colors.white;font.pixelSize:9;elide:Text.ElideRight
            }
            ListView {
                id:list
                objectName:"creationStationIconList"
                anchors.top:heading.bottom;anchors.topMargin:3;anchors.bottom:parent.bottom
                anchors.left:parent.left;anchors.right:parent.right;anchors.rightMargin:rail.reservedExtent+3
                clip:true;spacing:2;model:panel.draft.catalog
                boundsBehavior:Flickable.StopAtBounds;interactive:contentHeight>height
                keyNavigationEnabled:false
                currentIndex:panel.draft.catalog.findIndex(row=>row.id===panel.draft.selectedId)
                Component.onCompleted:positionViewAtIndex(Math.max(0,currentIndex),ListView.Contain)
                delegate:ActionButton {
                    required property var modelData
                    required property int index
                    objectName:"creationStationIconRow_"+modelData.id
                    width:list.width;height:25;label:modelData.label;contentPadding:6
                    labelPixelSize:10;labelHorizontalAlignment:Text.AlignLeft
                    accentColor:Colors.cyan;selected:!panel.draft.importedSelected&&panel.draft.selectedId===modelData.id
                    acceptedButtons:Qt.LeftButton;keyboardActivationSignal:"leftClicked"
                    activeFocusOnTab:visible&&enabled;keyboardSelected:activeFocus
                    Accessible.name:label
                    onActiveFocusChanged:if(activeFocus)list.positionViewAtIndex(index,ListView.Contain)
                    onLeftClicked:panel.draft.selectIcon(modelData.id)
                    onWheel:wheel=>rail.handleWheel(wheel)
                    Keys.onReturnPressed:panel.draft.selectIcon(modelData.id)
                    Keys.onSpacePressed:panel.draft.selectIcon(modelData.id)
                }
            }
            NeonScrollBar {
                id:rail
                objectName:"creationStationIconScrollRail"
                flickable:list;accountForContentOrigin:true;geometryMode:"viewport"
                anchors.top:list.top;anchors.bottom:list.bottom;anchors.right:parent.right
                minimumHandleHeight:12;topInset:1;bottomInset:1;edgeInset:0
                handleStyle:"bar";railColor:Colors.cyan;handleColor:Colors.magenta;handleBorderColor:Colors.magenta
                visible:list.height>0&&list.contentHeight>list.height
            }
        }
        SectionFrame {
            id:preview
            objectName:"creationStationIconPreviewPanel"
            width:Math.max(0,layout.width-2*layout.spacing-catalog.width-importPanel.width);height:parent.height
            inset:4;fillColor:Colors.black;fillOpacity:.35;borderColor:Colors.white;borderOpacity:.35;borderWidth:1
            GohuText {
                id:previewHeading
                anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right;height:14
                text:panel.draft.previewLabel;color:Colors.white;font.pixelSize:10;elide:Text.ElideRight
            }
            Item {
                anchors.top:previewHeading.bottom;anchors.topMargin:3
                anchors.bottom:details.top;anchors.bottomMargin:3
                anchors.left:parent.left;anchors.right:parent.right;clip:true
                Image {
                    id:art
                    objectName:"creationStationIconSpecimen"
                    readonly property bool previewReady: status===Image.Ready
                    anchors.centerIn:parent
                    width:Math.max(0,Math.min(parent.width,parent.height,160));height:width
                    source:panel.draft.previewSource;fillMode:Image.PreserveAspectFit
                    sourceSize:Qt.size(256,256);smooth:true;cache:false
                    Accessible.name:panel.draft.previewLabel+" icon preview"
                }
                GohuText {
                    anchors.fill:parent;visible:art.status===Image.Error
                    text:"PREVIEW UNAVAILABLE";color:Colors.cyan;font.pixelSize:9
                    wrapMode:Text.WordWrap;horizontalAlignment:Text.AlignHCenter;verticalAlignment:Text.AlignVCenter
                }
            }
            GohuText {
                id:details;objectName:"creationStationIconIdentity"
                anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom;height:31
                text:panel.draft.importedSelected&&panel.draft.importedIcon
                    ?"PNG // "+panel.draft.importedIcon.source.width+" × "+panel.draft.importedIcon.source.height+"\nSHA-256 "+panel.draft.importedIcon.source.sha256
                    :"BUNDLED SVG // "+(panel.draft.selectedRow?.path??"")
                textFormat:Text.PlainText;color:Colors.cyan;font.pixelSize:9;wrapMode:Text.Wrap;clip:true
            }
        }
        SectionFrame {
            id:importPanel
            objectName:"creationStationIconImportPanel"
            width:Math.min(145,Math.floor((layout.width-2*layout.spacing)*.29));height:parent.height
            inset:4;fillColor:Colors.black;fillOpacity:.45;borderColor:Colors.white;borderOpacity:.35;borderWidth:1
            GohuText {
                id:title;anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right;height:14
                text:"ICON // IMPORT";color:Colors.white;font.pixelSize:9;elide:Text.ElideRight
            }
            GohuText {
                anchors.top:title.bottom;anchors.topMargin:3;anchors.bottom:notice.top;anchors.bottomMargin:3
                anchors.left:parent.left;anchors.right:parent.right
                text:panel.draft.importedIcon?"PNG SOURCE\n"+panel.draft.importedIcon.source.width+" × "+panel.draft.importedIcon.source.height+"\nSESSION PREVIEW ONLY"
                    :"PNG // LOCAL ONLY\nSVG IMPORT NOT CONNECTED\nNO INSTALL / SAVE"
                textFormat:Text.PlainText;wrapMode:Text.WordWrap;clip:true
                color:Colors.cyan;font.pixelSize:9;horizontalAlignment:Text.AlignHCenter;verticalAlignment:Text.AlignVCenter
            }
            GohuText {
                id:notice;objectName:"creationStationIconImportNotice"
                anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:buttons.top;anchors.bottomMargin:3
                height:20;text:panel.draft.importNotice
                color:Colors.cyan;font.pixelSize:8;wrapMode:Text.WordWrap;clip:true
            }
            Column {
                id:buttons;anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom;spacing:3
                ModeButton {
                    objectName:"creationStationIconImport"
                    width:parent.width;height:23;textOnly:true;bordered:false;labelFontSize:9;labelText:"IMPORT"
                    enabled:!panel.picking;Accessible.name:"Choose a local PNG icon"
                    activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                    onTriggered:panel.choose();Keys.onReturnPressed:panel.choose();Keys.onSpacePressed:panel.choose()
                }
                ModeButton {
                    objectName:"creationStationIconImportPreview"
                    width:parent.width;height:23;textOnly:true;bordered:false;labelFontSize:9;labelText:"PREVIEW"
                    enabled:!!panel.draft.importedIcon&&!panel.picking;selected:panel.draft.importedSelected
                    Accessible.name:"Preview imported PNG";activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                    onTriggered:panel.draft.previewImport();Keys.onReturnPressed:panel.draft.previewImport();Keys.onSpacePressed:panel.draft.previewImport()
                }
                ModeButton {
                    objectName:"creationStationIconImportClear"
                    width:parent.width;height:23;textOnly:true;bordered:false;labelFontSize:9;labelText:"CLEAR"
                    enabled:!!panel.draft.importedIcon&&!panel.picking;Accessible.name:"Clear session imported PNG"
                    activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                    onTriggered:panel.draft.clearImport();Keys.onReturnPressed:panel.draft.clearImport();Keys.onSpacePressed:panel.draft.clearImport()
                }
            }
        }
    }
}
