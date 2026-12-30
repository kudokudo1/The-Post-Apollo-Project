import QtQuick
import QtQuick.Window
import "../../../components" as Shared
import "../../../components/MenuKeyboardFocusPolicy.js" as FocusPolicy
Window {
    id:window;visible:true;width:650;height:440
    color:"#221326"
    property int menuKeys:0
    property int safeActions:0
    property int searchCommands:0
    readonly property bool guarded:FocusPolicy.protectedFocus(activeFocusItem)
    property alias navigator:nav
    property alias anchor:home
    property alias siblingWindow:sibling
    Item {
        id:home;objectName:"menuHome";anchors.fill:parent;focus:true
        Keys.onPressed:event=>{
            if(window.guarded){event.accepted=false;return;}
            if(event.key===Qt.Key_Return&&nav.activate()){event.accepted=true;return;}
            event.accepted=nav.handleDirectionKey(event.key,event.modifiers)
        }
        Shared.ActionButton {
            objectName:"safeAction";x:480;y:5;width:150;height:25;label:"SAFE";
            keyboardActivationSignal:"leftClicked"
            onLeftClicked:window.safeActions++
        }
        Shared.WidgetContentKeyboardNavigator {id:nav;objectName:"navigator";anchors.fill:parent;contentRoot:home;navigationActive:true}
        TextInput {
            id:query;objectName:"directSearch";x:5;y:5;width:450;height:32;color:"white";text:"Alpha Beta Gamma";font.pixelSize:20
            selectByMouse:true
            Keys.priority:Keys.BeforeItem
            Keys.onShortcutOverride:event=>{
                if(FocusPolicy.searchNavigationReserved(event.key,event.modifiers,activeFocus,text.length>0,inputMethodComposing))event.accepted=true
            }
            Keys.onPressed:event=>{
                if(FocusPolicy.searchNavigationReserved(event.key,event.modifiers,activeFocus,text.length>0,inputMethodComposing)){
                    event.accepted=false;return
                }
                if(event.key===Qt.Key_Tab||event.key===Qt.Key_Backtab||
                    ((event.key===Qt.Key_Left||event.key===Qt.Key_Right)&&event.modifiers!==0)){
                    window.searchCommands++;event.accepted=true
                }
            }
        }
        Shared.PromptTextEditor {
            id:prompt;objectName:"actualPrompt";x:5;y:50;width:420;height:48;singleLine:true
            text:"One Two Three";editorObjectName:"promptNative";fontPixelSize:18
        }
        Shared.PromptTextEditor {
            id:chat;objectName:"actualChat";x:5;y:120;width:420;height:90
            text:"Line one\nLine two";editorObjectName:"chatNative";fontPixelSize:18
        }
        TextEdit {
            objectName:"body";x:5;y:225;width:420;height:80;color:"white";font.pixelSize:18;text:"Notes example\nSecond line";selectByMouse:true
        }
        Shared.SelectorSlider {
            objectName:"dial";x:5;y:330;width:380;height:30;
            selectorProfile:"step";horizontalLayout:true;minimumValue:0;maximumValue:100;currentValue:30
            activeFocusOnTab:true
        }
    }
    // These are actual Qt shortcuts, not simulated method calls. Their
    // guarded eligibility matches WindowShortcut and legacy app-scope owners.
    Shortcut {sequence:"Shift+S";context:Qt.ApplicationShortcut;enabled:window.active&&!window.guarded;onActivated:window.menuKeys++}
    Shortcut {sequence:"Shift+Left";context:Qt.WindowShortcut;enabled:!window.guarded;onActivated:window.menuKeys++}
    Shortcut {sequence:"Ctrl+Left";context:Qt.WindowShortcut;enabled:!window.guarded;onActivated:window.menuKeys++}
    Shortcut {sequence:"Tab";context:Qt.WindowShortcut;enabled:!window.guarded;onActivated:window.menuKeys++}
    Shortcut {sequence:"Shift+Tab";context:Qt.WindowShortcut;enabled:!window.guarded;onActivated:window.menuKeys++}
    Shortcut {sequence:"Ctrl+Z";context:Qt.WindowShortcut;enabled:!window.guarded;onActivated:window.menuKeys++}
    Shortcut {sequence:"Alt+Z";context:Qt.WindowShortcut;enabled:!window.guarded;onActivated:window.menuKeys++}
    Window {
        id:sibling;objectName:"siblingWindow";width:300;height:100;visible:false;transientParent:null
        TextInput {objectName:"otherWindowField";anchors.fill:parent;focus:true;text:"Other window";color:"white"}
    }
}
