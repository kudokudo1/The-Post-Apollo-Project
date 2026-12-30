import QtQuick
import "../components"

Item {
    id:panel
    objectName:"creationStationIconCatalog"
    required property var draft
    property bool capturedLook:false
    property bool assignmentMode:false
    property string assignmentLabel:""
    property bool hasAssignment:false
    readonly property bool assignable: !!draft && (draft.importedSelected ? !!draft.importedIcon :
        !!draft.selectedRow && (["glyph","emoji"].includes(draft.selectedRow.group) ||
            (draft.selectedRow.group==="artwork" && !!draft.selectedRow.path && !draft.selectedRow.specimen)))
    property alias assignmentHost:assignedButtonHost
    signal assignRequested()
    signal clearAssignmentRequested()
    property string familyOverride:""
    readonly property var installedFamilies:Qt.fontFamilies()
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
                text:"CATALOG // "+panel.draft.groupRows.length+" "+panel.draft.selectedGroup.toUpperCase();color:Colors.white;font.pixelSize:9;elide:Text.ElideRight
            }
            Row {
                id:groupRail
                anchors.top:heading.bottom;anchors.topMargin:2
                anchors.left:parent.left;anchors.right:parent.right;height:24;spacing:2
                Repeater {
                    model:panel.draft.groups
                    ModeButton {
                        required property var modelData
                        objectName:"creationStationIconGroup_"+modelData.id
                        width:(groupRail.width-3*groupRail.spacing)/4;height:parent.height
                        textOnly:true;bordered:false;labelFontSize:8
                        labelText:modelData.label;selected:panel.draft.selectedGroup===modelData.id
                        Accessible.name:modelData.label+" icon sources"
                        activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                        onTriggered:panel.draft.selectGroup(modelData.id)
                        Keys.onReturnPressed:panel.draft.selectGroup(modelData.id)
                        Keys.onSpacePressed:panel.draft.selectGroup(modelData.id)
                    }
                }
            }
            ListView {
                id:list
                objectName:"creationStationIconList"
                anchors.top:groupRail.bottom;anchors.topMargin:2;anchors.bottom:parent.bottom
                anchors.left:parent.left;anchors.right:parent.right;anchors.rightMargin:rail.reservedExtent+3
                clip:true;spacing:2;model:panel.draft.groupRows
                boundsBehavior:Flickable.StopAtBounds;interactive:contentHeight>height
                keyNavigationEnabled:false
                currentIndex:panel.draft.groupRows.findIndex(row=>row.id===panel.draft.selectedId)
                Component.onCompleted:positionViewAtIndex(Math.max(0,currentIndex),ListView.Contain)
                delegate:ModeButton {
                    required property var modelData
                    required property int index
                    objectName:"creationStationIconRow_"+modelData.id
                    width:list.width;height:24;textOnly:true;bordered:false;labelFontSize:10;labelText:modelData.label
                    selected:!panel.draft.importedSelected&&panel.draft.selectedId===modelData.id
                    activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                    Accessible.name:labelText
                    onActiveFocusChanged:if(activeFocus)list.positionViewAtIndex(index,ListView.Contain)
                    onTriggered:panel.draft.selectIcon(modelData.id)
                    onWheel:wheel=>rail.handleWheel(wheel)
                    Keys.onReturnPressed:panel.draft.selectIcon(modelData.id)
                    Keys.onSpacePressed:panel.draft.selectIcon(modelData.id)
                }
            }
            NeonScrollBar {
                id:rail
                objectName:"creationStationIconScrollRail"
                flickable:list;accountForContentOrigin:true;geometryMode:"viewport"
                mountingParent:panel
                x:layout.x+catalog.x+catalog.leftInset+list.x+list.width+3
                y:layout.y+catalog.y+catalog.topInset+list.y
                height:list.height
                preserveDragOffset:true;protectHandleDragFromAncestor:true
                handleStyle:"star";railColor:Colors.cyan;handleColor:Colors.magenta;handleBorderColor:Colors.magenta
                visible:scrollable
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
                    visible:panel.draft.importedSelected||panel.draft.selectedRow?.group==="artwork"&&!!panel.draft.selectedRow?.path
                    source:visible?panel.draft.previewSource:"";fillMode:Image.PreserveAspectFit
                    sourceSize:Qt.size(256,256);smooth:true;cache:false
                    Accessible.name:panel.draft.previewLabel+" icon preview"
                }
                Loader {
                    anchors.fill:parent
                    active:!panel.draft.importedSelected&&panel.draft.selectedRow?.group==="artwork"&&!!panel.draft.selectedRow?.specimen
                    sourceComponent:CreationStationIconVisualSpecimen {row:panel.draft.selectedRow}
                }
                Text {
                    id:glyph
                    objectName:"creationStationGlyphSpecimen"
                    anchors.fill:parent
                    visible:!panel.draft.importedSelected&&["glyph","emoji"].includes(panel.draft.selectedRow?.group)
                    text:visible?panel.draft.selectedRow.glyph:"";textFormat:Text.PlainText
                    font.family:panel.familyOverride||panel.draft.selectedRow?.font||""
                    font.pixelSize:Math.min(44,Math.max(10,parent.width/Math.max(2,text.length)*1.5))
                    fontSizeMode:Text.Fit;minimumPixelSize:8
                    color:Colors.cyan;horizontalAlignment:Text.AlignHCenter;verticalAlignment:Text.AlignVCenter
                }
                FontInfo {id:glyphInfo;font:glyph.font}
                Loader {
                    anchors.fill:parent
                    active:!panel.draft.importedSelected&&panel.draft.selectedRow?.group==="animated"
                    sourceComponent:CreationStationAnimatedIconPreview {
                        row:panel.draft.selectedRow
                        familyOverride:panel.familyOverride
                    }
                }
                GohuText {
                    anchors.fill:parent;visible:art.visible&&art.status===Image.Error
                    text:"PREVIEW UNAVAILABLE";color:Colors.cyan;font.pixelSize:9
                    wrapMode:Text.WordWrap;horizontalAlignment:Text.AlignHCenter;verticalAlignment:Text.AlignVCenter
                }
            }
            GohuText {
                id:details;objectName:"creationStationIconIdentity"
                anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:assignmentControls.top;height:panel.draft.importedSelected||panel.draft.selectedRow?.group==="artwork"&&!panel.draft.selectedRow?.specimen?31:Math.min(66,preview.height*.38)
                text:panel.draft.importedSelected&&panel.draft.importedIcon
                    ?"PNG // "+panel.draft.importedIcon.source.width+" × "+panel.draft.importedIcon.source.height+"\nSHA-256 "+panel.draft.importedIcon.source.sha256
                    :panel.draft.selectedRow?.group==="artwork"?(panel.draft.selectedRow?.specimen?panel.draft.selectedRow.description+"\n"+panel.draft.selectedRow.source:"BUNDLED SVG // "+(panel.draft.selectedRow?.path??""))
                    :panel.draft.selectedRow?.group==="animated"?(panel.draft.selectedRow.description+"\n"+panel.draft.selectedRow.source)
                    :("SOURCE "+panel.draft.selectedRow.source+"\n"+Array.from(glyph.text).map(c=>"U+"+c.codePointAt(0).toString(16).toUpperCase().padStart(4,"0")).join(" ")
                        +"\nSOURCE FONT "+(panel.draft.selectedRow.font||"Qt default")+" // PREVIEW "+glyphInfo.family
                        +((glyph.font.family&&!panel.installedFamilies.includes(glyph.font.family))?" // REQUESTED FONT UNAVAILABLE; QT FALLBACK":" // GLYPH FALLBACK MAY APPLY"))
                textFormat:Text.PlainText;color:Colors.cyan;font.pixelSize:9;wrapMode:Text.Wrap;clip:true
            }
            Row {
                id:assignmentControls
                objectName:"creationStationIconAssignmentControls"
                anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom
                visible:panel.assignmentMode;height:visible?76:0;spacing:4
                Item {
                    id:assignedButtonHost
                    objectName:"creationStationIconAssignedButtonHost"
                    width:Math.min(100,Math.max(36,parent.width*.38));height:parent.height
                }
                Column {
                    width:Math.max(0,parent.width-assignedButtonHost.width-parent.spacing);spacing:2
                    GohuText {width:parent.width;height:14;text:panel.assignmentLabel;color:Colors.white;font.pixelSize:9;elide:Text.ElideRight}
                    ModeButton {
                        objectName:"creationStationUniversalAssignIcon"
                        width:parent.width;height:24;textOnly:true;bordered:false;labelFontSize:9
                        labelText:panel.assignable?"ASSIGN":"PREVIEW ONLY";enabled:panel.assignable&&!panel.picking
                        Accessible.name:"Assign selected source to the current local button specimen"
                        activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                        onTriggered:panel.assignRequested()
                        Keys.onReturnPressed:if(enabled)panel.assignRequested()
                        Keys.onSpacePressed:if(enabled)panel.assignRequested()
                    }
                    ModeButton {
                        objectName:"creationStationUniversalClearIcon"
                        width:parent.width;height:24;textOnly:true;bordered:false;labelFontSize:9
                        labelText:"RESTORE ICON";enabled:panel.hasAssignment
                        Accessible.name:"Restore original button artwork"
                        activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                        onTriggered:panel.clearAssignmentRequested()
                        Keys.onReturnPressed:if(enabled)panel.clearAssignmentRequested()
                        Keys.onSpacePressed:if(enabled)panel.clearAssignmentRequested()
                    }
                }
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
