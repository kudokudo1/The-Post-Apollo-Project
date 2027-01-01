import QtQuick
import "../components"

Item{
    id:root
    objectName:"soulCanvasDocumentMenu"
    signal createRequested()
    signal closePageRequested()
    signal saveRequested()
    signal saveAsRequested()
    signal exportRequested()
    signal exportLayerRequested()
    signal exportPagesRequested()
    signal timelapseRequested()
    signal catalogRequested()
    signal openFileRequested()
    signal importClipboardRequested()
    signal importPhotoRequested()
    signal importRequested()
    property bool busy:false
    property bool canClose:false
    property bool canExportAnimation:false
    property bool canExportPages:false
    readonly property var rows:[
        {id:"new",label:"New",ready:true},
        {id:"new-clipboard",label:"Create New from Clipboard",ready:!root.busy},
        {id:"new-library",label:"Create New from Photo Library",ready:!root.busy},
        {id:"open",label:"Open",ready:!root.busy},{id:"recent",label:"Recent",submenu:true,ready:!root.busy},
        {divider:true},
        {id:"close",label:"Close",ready:root.canClose},
        {id:"save",label:"Save",ready:root.canClose&&!root.busy},{id:"save-as",label:"Save As",ready:root.canClose&&!root.busy},
        {id:"save-duplicate",label:"Save Duplicate",submenu:true},{id:"revert",label:"Revert"},
        {id:"export",label:"Export",ready:root.canClose&&!root.busy},{id:"export-layer",label:"Export Single Layer",submenu:true,ready:root.canClose&&!root.busy},
        {id:"export-pages",label:"Export Multiple Pages",submenu:true,ready:root.canExportPages&&!root.busy},{id:"export-animation",label:"Export Timelapse",submenu:true,ready:root.canExportAnimation},
        {divider:true},
        {id:"import",label:"Import",submenu:true,ready:root.canClose&&!root.busy},{id:"batch",label:"Batch Process"},{id:"share",label:"Quick Share"}
    ]
    clip:true
    Rectangle{anchors.fill:parent;color:Colors.black;opacity:.96}
    PrismBorderGlow{anchors.fill:parent;flameMode:true;compact:true;strength:.65}
    Flickable{
        id:view;objectName:"soulCanvasDocumentMenuViewport"
        anchors.fill:parent;anchors.margins:3;anchors.rightMargin:content.height>height?bar.reservedExtent+3:3
        clip:true;boundsBehavior:Flickable.StopAtBounds;flickableDirection:Flickable.VerticalFlick
        contentWidth:width;contentHeight:content.implicitHeight;interactive:contentHeight>height
        Column{
            id:content;width:view.width;spacing:2
            SoulMenuHashText{width:parent.width;height:18;text:"CANVAS";color:Colors.yellow;font.pixelSize:12}
            Repeater{
                model:root.rows
                Loader{
                    required property var modelData
                    width:content.width;height:modelData.divider?5:23
                    sourceComponent:modelData.divider?separator:command
                    Component{id:separator;PrismBorderGlow{anchors.fill:parent;flameMode:true;compact:true;divider:true;strength:.6}}
                    Component{
                        id:command
                        Item{
                            id:commandRow
                            property var row:parent.modelData
                            width:parent.width;height:parent.height
                            opacity:row.ready===true?1:.45
                            SoulSettingsModeButton{
                                id:commandButton
                                objectName:"soulCanvasCommand_"+commandRow.row.id
                                anchors.left:parent.left;anchors.top:parent.top;anchors.bottom:parent.bottom
                                width:parent.width-(commandRow.row.submenu?15:0)
                                textOnly:true;labelFontSize:9;labelText:commandRow.row.label
                                readonly property bool openKey:commandRow.row.id==="open"
                                customArtwork:openKey||["save","save-as"].includes(commandRow.row.id)
                                idlePrimaryColor:openKey?Colors.orange:Colors.cyan
                                readonly property bool saveLightFace:customArtwork&&!openKey&&Qt.colorEqual(color,Colors.yellow)
                                Row{
                                    anchors.centerIn:parent;spacing:4;visible:commandButton.customArtwork&&!commandButton.openKey
                                    Image{readonly property bool artworkReady:status===Image.Ready;objectName:"soulCanvasSaveCardArtwork_"+commandRow.row.id;width:13;height:17;source:commandButton.saveLightFace?"../assets/icons/save-card-light-face.svg":"../assets/icons/save-card.svg";sourceSize.width:13;sourceSize.height:17;fillMode:Image.PreserveAspectFit}
                                    SoulMenuHashText{objectName:"soulCanvasSaveCaption_"+commandRow.row.id;height:17;verticalAlignment:Text.AlignVCenter;surfaceSelectable:false;surfaceRole:"control";text:commandRow.row.label;color:commandButton.saveLightFace?Colors.black:Colors.white;font.pixelSize:9}
                                }
                                Loader {
                                    active:commandButton.openKey;anchors.centerIn:parent
                                    width:Math.min(parent.width,68);height:parent.height
                                    sourceComponent:Row {
                                        spacing:4
                                        OpenControlArtwork{width:34;height:Math.min(15,commandButton.height-4);horizontal:true;anchors.verticalCenter:parent.verticalCenter;illuminate:commandButton.interactive&&!commandButton.hovered&&!commandButton.pressed&&!commandButton.selected}
                                        SoulMenuHashText{height:parent.height;verticalAlignment:Text.AlignVCenter;surfaceSelectable:false;surfaceRole:"control";text:commandRow.row.label;color:commandButton.primaryColor;font.pixelSize:9}
                                    }
                                }
                                interactive:commandRow.row.ready===true
                                Accessible.name:labelText
                                Accessible.description:interactive?"Canvas document command":"Unavailable: document workflow not connected"
                                activeFocusOnTab:interactive
                                onTriggered:if(interactive){if(commandRow.row.id==="new")root.createRequested();else if(commandRow.row.id==="close")root.closePageRequested();else if(commandRow.row.id==="save")root.saveRequested();else if(commandRow.row.id==="save-as")root.saveAsRequested();else if(commandRow.row.id==="export")root.exportRequested();else if(commandRow.row.id==="export-layer")root.exportLayerRequested();else if(commandRow.row.id==="export-pages")root.exportPagesRequested();else if(commandRow.row.id==="export-animation")root.timelapseRequested();else if(commandRow.row.id==="open")root.openFileRequested();else if(commandRow.row.id==="recent")root.catalogRequested();else if(commandRow.row.id==="new-clipboard")root.importClipboardRequested();else if(commandRow.row.id==="new-library")root.importPhotoRequested();else if(commandRow.row.id==="import")root.importRequested();}
                            }
                            SoulMenuHashText{
                                objectName:"soulCanvasSubmenuArrow_"+commandRow.row.id
                                surfaceSelectable:false;surfaceRole:"control"
                                anchors.right:parent.right;anchors.verticalCenter:parent.verticalCenter
                                width:15;height:parent.height;visible:commandRow.row.submenu===true
                                // Exact canonical right-facing directional glyph from ResizeButton.qml.
                                text:"⮞";color:Colors.rose;font.pixelSize:12
                                horizontalAlignment:Text.AlignHCenter;verticalAlignment:Text.AlignVCenter
                            }
                        }
                    }
                }
            }
            SoulMenuHashText{width:parent.width;text:"DIMMED // NOT CONNECTED";color:Colors.rose;font.pixelSize:8;wrapMode:Text.Wrap}
        }
    }
    NeonScrollBar{
        id:bar;flickable:view;geometryHost:root
        handleStyle:"star";starSceneGraphRenderer:true;edgeInset:1;railWidth:2
        railColor:Colors.orange;handleColor:Colors.rose;railGlowEnabled:false;handleGlowEnabled:false
    }
}
