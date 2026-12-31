import QtQuick
import "../components"
import "../components/TimePunctuation.js" as Typography
Item{
    id:panel
    objectName:"soulSelectionPanel"
    required property var viewport
    required property var workspace
    signal closeRequested()
    readonly property var shortcutRows:workspace.draft.shortcutDraft.rows
    readonly property var rows:[
        {id:"all",label:"All",shortcut:"select-all-region"},{id:"deselect",label:"Deselect",shortcut:"deselect-region"},{id:"inverse",label:"Inverse",shortcut:"inverse-region"},
        {id:"line1"},{id:"expand",label:"Expand"},{id:"contract",label:"Contract"},
        {id:"line2"},{id:"opacity",label:"Create Selection from Layer/Opacity"},{id:"brightness",label:"Create Selection from Layer/Brightness"},{id:"highlight",label:"Highlight Outside"},
        {id:"line3"},{id:"transform",label:"Transform",shortcut:"scale-rotate"},{id:"mesh",label:"Mesh Transform"},{id:"border",label:"Draw Selection Border",shortcut:"draw-region-border"}]
    SoulMenuFrame{id:chrome;anchors.fill:parent;title:"SELECTION";backObjectName:"soulSelectionBack";onBackRequested:panel.closeRequested()}
    Item{
        parent:chrome.bodyHost;anchors.fill:parent
        Flickable{
            id:scroll;objectName:"soulSelectionScroll";anchors.fill:parent;anchors.rightMargin:bar.reservedExtent+2;clip:true
            contentWidth:width;contentHeight:column.implicitHeight;boundsBehavior:Flickable.StopAtBounds;flickableDirection:Flickable.VerticalFlick
            Column{
                id:column;width:scroll.width;spacing:2
                Repeater{
                    model:panel.rows
                    Item{
                        required property var modelData;width:column.width;height:modelData.id.startsWith("line")?7:26
                        Rectangle{anchors.verticalCenter:parent.verticalCenter;width:parent.width;height:1;color:Colors.orange;opacity:.65;visible:parent.modelData.id.startsWith("line")}
                        SoulSettingsModeButton{
                            id:row;anchors.fill:parent;visible:!parent.modelData.id.startsWith("line")
                            objectName:"soulSelection_"+parent.modelData.id;textOnly:true;labelFontSize:10
                            readonly property string reason:visible?panel.viewport.selectionMenuReason(parent.modelData.id):""
                            readonly property string hotkeyHint:panel.shortcutRows.find(r=>r.id===parent.modelData.shortcut)?.chord??""
                            labelText:(parent.modelData.id==="highlight"?(selected?"✓  ":"□  "):"")+(parent.modelData.label??"")+(hotkeyHint?"   "+hotkeyHint:"")
                            labelTextFormatter:value=>{const text=String(value),hint=row.hotkeyHint;if(!hint||!text.endsWith(hint))return Typography.plain(text);return Typography.plain(text.slice(0,-hint.length))+'<font color="'+String(row.pressed?row.pressedPrimaryColor:Colors.orange)+'">'+Typography.escapePart(hint)+'</font>';}
                            enabled:!reason;opacity:enabled?1:.45
                            selected:parent.modelData.id==="highlight"&&panel.viewport.highlightSelectionOutside
                            activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                            function activate(){panel.workspace.runSelectionAction(parent.modelData.id)}
                            onActiveFocusChanged:if(activeFocus){const y=parent.y;scroll.contentY=Math.max(0,Math.min(scroll.contentHeight-scroll.height,y<scroll.contentY?y:y+height>scroll.contentY+scroll.height?y+height-scroll.height:scroll.contentY));}
                            onTriggered:activate()
                            Keys.onReturnPressed:activate()
                            Keys.onSpacePressed:activate()
                        }
                    }
                }
                GohuText{width:parent.width;wrapMode:Text.Wrap;text:"EXPAND / CONTRACT / BORDER // 1 LOGICAL PIXEL PER ACTION";color:Colors.cyan;font.pixelSize:9}
                GohuText{width:parent.width;wrapMode:Text.Wrap;text:panel.viewport.doc.notice||"LAYER SOURCE // OWN OPACITY & MASK; BINARY DARKNESS OR ALPHA, NO BACKDROP";color:Colors.yellow;font.pixelSize:10}
            }
        }
        NeonScrollBar{id:bar;flickable:scroll;mountingParent:parent;geometryHost:parent;barAreaWidth:8;barHandleWidth:5;railWidth:2;railColor:Colors.orange;handleColor:Colors.rose}
    }
}
