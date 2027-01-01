import QtQuick
import QtQuick.Controls as Controls
import "../components"

Controls.Popup{
    id:panel;objectName:"soulPaperProperties"
    required property var owner
    property string boardId:""
    property var expected:null
    property string notice:""
    popupType:Controls.Popup.Item;focus:true;margins:5;padding:5
    width:Math.max(156,Math.min(220,(parent?.Window.width??230)-10));height:Math.min(300,(parent?.Window.height??310)-10)
    closePolicy:Controls.Popup.CloseOnEscape|Controls.Popup.CloseOnPressOutside
    background:Rectangle{color:Colors.black;border.width:1;border.color:Colors.rose;PrismBorderGlow{anchors.fill:parent;compact:true;flameMode:true;strength:.65}}
    SoulColorDraft{id:paperDraft}
    function edit(b){if(!owner.paperEditable(b))return false;boardId=b.id;expected=owner.paperState(b);notice="";paperDraft.selectHex(b.metadata?.paperColor??b.metadata?.paperColorMemory??"#ffffff");hex.text=paperDraft.selectedHex;open();return true;}
    function apply(){if(!hex.acceptableInput)return false;if(!owner.setPaperColor(hex.text,expected,boardId)){notice=owner.notice||"PAPER UNAVAILABLE";return false;}close();return true;}
    contentItem:Flickable{clip:true;contentWidth:width;contentHeight:body.implicitHeight;boundsBehavior:Flickable.StopAtBounds
        Column{id:body;width:parent.width;spacing:4
            SoulMenuHashText{width:parent.width;text:"PAPER COLOR";color:Colors.yellow;font.pixelSize:12}
            SoulMenuHashText{width:parent.width;text:"Page backing · not artwork";color:Colors.white;font.pixelSize:9}
            CreationStationColorWheel{objectName:"soulPaperPropertiesWheel";draft:paperDraft;anchors.horizontalCenter:parent.horizontalCenter;width:Math.min(parent.width,132);height:width}
            Row{width:parent.width;height:24;spacing:2
                Repeater{model:["r","g","b"];SoulWheelRgbInput{required property string modelData;channel:modelData;draft:paperDraft;namePrefixOverride:"soulPaperPropertiesRgb";width:(parent.width-4)/3;height:parent.height}}
            }
            Row{width:parent.width;height:24;spacing:3
                Rectangle{width:20;height:20;anchors.verticalCenter:parent.verticalCenter;color:paperDraft.selectedHex;border.width:1;border.color:Colors.white}
                ApolloTextInput{id:hex;objectName:"soulPaperPropertiesHex";width:Math.max(0,parent.width-23);height:24;text:paperDraft.selectedHex;color:Colors.white;selectByMouse:true;maximumLength:7;validator:RegularExpressionValidator{regularExpression:/^#[0-9a-fA-F]{6}$/}
                    onTextChanged:if(acceptableInput&&text.toUpperCase()!==paperDraft.selectedHex)paperDraft.selectHex(text)
                    Connections{target:paperDraft;function onSelectedHexChanged(){if(hex.text.toUpperCase()!==paperDraft.selectedHex)hex.text=paperDraft.selectedHex;}}
                }
            }
            SoulMenuHashText{width:parent.width;visible:panel.notice!=="";text:panel.notice;color:Colors.orange;font.pixelSize:9;wrapMode:Text.Wrap}
            Row{width:parent.width;height:24;spacing:3
                ModeButton{objectName:"soulPaperPropertiesApply";width:(parent.width-3)/2;height:24;textOnly:true;labelText:"APPLY";interactive:hex.acceptableInput;onTriggered:panel.apply()}
                SoulCancelButton{objectName:"soulPaperPropertiesCancel";width:(parent.width-3)/2;height:24;label:"CANCEL";onTriggered:panel.close()}
            }
        }
    }
}
