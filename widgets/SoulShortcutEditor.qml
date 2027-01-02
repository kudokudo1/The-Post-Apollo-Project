import QtQuick
import "../components"

Item {
    id:editor
    objectName:"soulHotkeysPage"
    required property var draft
    property bool settingsBorders:false
    property string editingRow:""
    property var pendingShare:null
    property string captureNotice:""
    readonly property bool capturing:editingRow!==""
    clip:true
    function cancelCapture(){
        editingRow="";pendingShare=null;captureNotice="";keyCapture.focus=false;
    }
    function beginCapture(id){
        cancelCapture();editingRow=id;captureNotice="PRESS A KEY OR CHORD";keyCapture.forceActiveFocus();
    }
    function acceptShare(){
        if(!pendingShare)return false;
        const p=pendingShare;
        if(!draft.rebind(editingRow,p.key,p.modifiers,true)){captureNotice=draft.notice;return false;}
        cancelCapture();return true;
    }
    function receiveKey(event){
        if(!capturing)return;
        event.accepted=true;
        if(event.isAutoRepeat)return;
        if(event.key===Qt.Key_Escape){cancelCapture();return;}
        if([Qt.Key_Control,Qt.Key_Shift,Qt.Key_Alt,Qt.Key_Meta,Qt.Key_AltGr].includes(event.key))return;
        pendingShare=null;
        const plan=draft.preview(editingRow,event.key,event.modifiers);
        if(!plan.ok){captureNotice=plan.reason;return;}
        if(plan.share){
            pendingShare={key:event.key,modifiers:event.modifiers};
            captureNotice="SHARE "+plan.chord+"? "+plan.cycleOrder.join(" → ");
            return;
        }
        if(draft.rebind(editingRow,event.key,event.modifiers)){cancelCapture();}
        else captureNotice=draft.notice;
    }

    Column {
        id:top
        anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right;spacing:3
        SoulMenuHashText{width:parent.width;text:"LOCAL SOUL HOTKEYS";color:Colors.yellow;font.pixelSize:11;wrapMode:Text.Wrap}
        SoulMenuHashText{
            objectName:"soulHotkeysLifetime";width:parent.width
            text:editor.draft.settingsLifetime+" · kept while Soul is open or closed; a full restart restores originals."
            color:Colors.white;font.pixelSize:9;wrapMode:Text.Wrap
        }
        SoulMenuHashText{
            width:parent.width
            text:"Click a chord, then press new keys. Original members lead shared tool cycles. Ctrl is Command on Linux."
            color:Colors.white;opacity:.85;font.pixelSize:9;wrapMode:Text.Wrap
        }
    }

    Flickable{
        id:list
        objectName:"soulHotkeysScroll"
        anchors.top:top.bottom;anchors.topMargin:3;anchors.left:parent.left;anchors.right:parent.right
        anchors.rightMargin:bar.reservedExtent+2;anchors.bottom:footer.top;anchors.bottomMargin:3
        clip:true;boundsBehavior:Flickable.StopAtBounds;flickableDirection:Flickable.VerticalFlick
        contentWidth:width;contentHeight:rows.implicitHeight
        function reveal(item){
            const p=item.mapToItem(rows,0,0);
            contentY=Math.max(0,Math.min(Math.max(0,contentHeight-height),p.y<contentY?p.y:p.y+item.height>contentY+height?p.y+item.height-height:contentY));
        }
        Column{
            id:rows;width:list.width;spacing:3
            Repeater{
                model:editor.draft.rows
                Item{
                    id:entry
                    required property var modelData
                    objectName:"soulHotkeyRow_"+modelData.id
                    width:rows.width
                    readonly property bool narrow:width<215
                    readonly property int rowInset:8
                    readonly property real resetWidth:38
                    readonly property real keyWidth:Math.min(104,Math.max(48,width-2*rowInset-resetWidth-5))
                    height:Math.max(chassis.measuredLabelHeight,actions.y+actions.height)+(status.visible?status.height+1:0)+6
                    SoulMenuCommandRow{
                        id:chassis
                        objectName:"soulHotkeyChassis_"+entry.modelData.id
                        anchors.fill:parent
                        interactive:false
                        bordered:editor.settingsBorders
                        idleBorderGlowEnabled:editor.settingsBorders
                        labelText:entry.modelData.label
                        commandTitleColor:entry.modelData.available?primaryColor:Colors.yellow
                        selectableLabel:true;wrapLabel:true;alignLabelTop:true
                        trailingReservation:entry.narrow?0:entry.keyWidth+entry.resetWidth+5
                    }
                    Row{
                        id:actions
                        anchors.right:parent.right;anchors.rightMargin:entry.rowInset;spacing:3;height:25
                        y:entry.narrow?chassis.measuredLabelHeight+2:1
                        SoulSettingsModeButton{
                            objectName:"soulHotkeyCapture_"+entry.modelData.id
                            width:entry.keyWidth;height:actions.height;textOnly:true
                            idlePrimaryColor:Colors.orange
                            shortcutOperator:editor.editingRow!==entry.modelData.id&&
                                ["zoom-in","zoom-out"].includes(entry.modelData.id)&&
                                ["+","-"].includes(entry.modelData.chord.slice(-1))
                            bordered:editor.settingsBorders;idleBorderGlowEnabled:editor.settingsBorders;labelFontSize:9
                            labelText:editor.editingRow===entry.modelData.id?"PRESS KEYS":entry.modelData.chord
                            selected:editor.editingRow===entry.modelData.id
                            enabled:!entry.modelData.locked
                            activeFocusOnTab:enabled
                            Accessible.name:"Change "+entry.modelData.label+" shortcut"
                            onTriggered:editor.beginCapture(entry.modelData.id)
                            onActiveFocusChanged:if(activeFocus)list.reveal(entry)
                        }
                        SoulSettingsModeButton{
                            objectName:"soulHotkeyReset_"+entry.modelData.id
                            width:entry.resetWidth;height:actions.height;textOnly:true;bordered:editor.settingsBorders;idleBorderGlowEnabled:editor.settingsBorders
                            resetArtwork:!entry.modelData.locked;labelFontSize:8;labelText:entry.modelData.locked?"FIXED":"RESET"
                            enabled:!entry.modelData.locked&&entry.modelData.customized
                            activeFocusOnTab:enabled
                            Accessible.name:"Reset "+entry.modelData.label+" shortcut"
                            onTriggered:{editor.cancelCapture();editor.draft.resetRow(entry.modelData.id);}
                            onActiveFocusChanged:if(activeFocus)list.reveal(entry)
                        }
                    }
                    SoulMenuHashText{
                        id:status
                        y:Math.max(chassis.measuredLabelHeight,actions.y+actions.height)+1
                        x:entry.rowInset;width:Math.max(1,parent.width-2*entry.rowInset)
                        visible:text.length>0
                        text:(entry.modelData.available?"":"UNAVAILABLE")+(entry.modelData.cycle?(entry.modelData.available?"":" · ")+"CYCLE "+entry.modelData.cycleOrder.join(" → "):"")
                        color:entry.modelData.available?Colors.cyan:Colors.yellow
                        font.pixelSize:8;wrapMode:Text.Wrap
                    }
                }
            }
        }
    }
    NeonScrollBar{
        id:bar;flickable:list;geometryHost:editor;boxTopInset:top.height+3;boxBottomInset:footer.height+3
        barAreaWidth:8;barHandleWidth:5;railWidth:2;railColor:Colors.orange;handleColor:Colors.rose
    }
    Column{
        id:footer
        anchors.bottom:parent.bottom;anchors.left:parent.left;anchors.right:parent.right;spacing:3
        SoulMenuHashText{
            objectName:"soulHotkeyNotice";width:parent.width
            visible:text.length>0
            text:editor.capturing?editor.captureNotice:editor.draft.notice
            color:Colors.yellow;font.pixelSize:9;wrapMode:Text.Wrap
        }
        Row{
            width:parent.width;height:visible?25:0;spacing:3
            visible:editor.capturing
            SoulSettingsModeButton{
                objectName:"soulHotkeyConfirmShare";width:(parent.width-3)/2;height:parent.height
                textOnly:true;labelText:"SHARE / CYCLE";labelFontSize:9;bordered:editor.settingsBorders;idleBorderGlowEnabled:editor.settingsBorders
                enabled:editor.pendingShare!==null
                onTriggered:editor.acceptShare()
            }
            SoulCancelButton{
                objectName:"soulHotkeyCancel";width:(parent.width-3)/2;height:parent.height
                label:"CANCEL";labelPixelSize:9
                onTriggered:editor.cancelCapture()
            }
        }
        SoulSettingsModeButton{resetArtwork:true;
            objectName:"soulHotkeysResetAll";width:parent.width;height:28
            textOnly:true;bordered:editor.settingsBorders;idleBorderGlowEnabled:editor.settingsBorders;labelText:"RESET ALL TO ORIGINAL";labelFontSize:10
            onTriggered:{editor.cancelCapture();editor.draft.resetAll();}
        }
    }
    FocusScope{
        id:keyCapture
        objectName:"soulHotkeyCaptureFocus"
        width:1;height:1;opacity:0
        property bool menuKeyboardInputOwned:true
        Keys.priority:Keys.BeforeItem
        Keys.onPressed:event=>editor.receiveKey(event)
    }
}
