import QtQuick
import QtTest
import "../../../widgets" as Deck
import "../../../components"

Item {
    id:stage
    width:190; height:120
    property int ordinary:0
    Item {id:other; activeFocusOnTab:true; width:10;height:10;x:130}
    Deck.MediaDeckPx6Menu {
        id:menu
        x:65;y:10;width:62;height:78
        ready:true;rangeFloor:-42;brightness:100;fxAvailable:true
        fxTwoMode:"freeze"
    }
    Deck.MediaDeckPx6FxKey {
        id:key
        x:8;y:10;width:40;height:40
        symbol:""
        available:menu.ready&&menu.fxAvailable
        freezeKeyboardMode:available&&menu.fxFreezeMode
        onFreezeHeld: down=>menu.setFxFreezeKeyboard(down)
        onOrdinaryTriggered: {
            stage.ordinary++;
            menu.openFxTwo(false);
        }
    }
    TestCase {
        name:"PX6FxFreezeKeyboard"
        when:windowShown
        function init(){
            menu.reset(); menu.fxTwoMode="freeze"; menu.ready=true; menu.fxAvailable=true;
            stage.ordinary=0; wait(20);
            key.forceActiveFocus(Qt.TabFocusReason); verify(key.activeFocus);
        }
        function test_keyboard_hold_release_no_toggle(){
            keyPress(Qt.Key_Space);
            tryCompare(menu,"fxFreezeKeyboardHeld",true);
            verify(menu.fxTwoPage&&menu.fxTwoDisplayEnabled&&!menu.fxFreezeLatched);
            keyRelease(Qt.Key_Space);
            tryCompare(menu,"fxFreezeKeyboardHeld",false);
            verify(!menu.fxTwoDisplayEnabled);
            wait(20);compare(stage.ordinary,0);
            mouseClick(key);
            tryCompare(menu,"fxFreezeLatched",true);
            compare(stage.ordinary,1);
            // Keyboard takes over any pointer latch, and release is OFF.
            key.forceActiveFocus(Qt.TabFocusReason);
            keyPress(Qt.Key_Space);
            tryCompare(menu,"fxFreezeKeyboardHeld",true);
            verify(!menu.fxFreezeLatched);
            keyRelease(Qt.Key_Space);
            tryCompare(menu,"fxTwoDisplayEnabled",false);
            compare(stage.ordinary,1);
        }
        function test_focus_and_bypass_cancel(){
            keyPress(Qt.Key_Return);
            tryCompare(menu,"fxFreezeKeyboardHeld",true);
            other.forceActiveFocus(Qt.TabFocusReason);
            tryCompare(menu,"fxFreezeKeyboardHeld",false);
            keyRelease(Qt.Key_Return);
            wait(20);compare(stage.ordinary,0);
            key.forceActiveFocus(Qt.TabFocusReason);
            keyPress(Qt.Key_Return);
            tryCompare(menu,"fxFreezeKeyboardHeld",true);
            menu.fxAvailable=false;
            tryCompare(menu,"fxFreezeKeyboardHeld",false);
            verify(!menu.fxFreezeLatched&&!menu.fxTwoDisplayEnabled&&!menu.fxTwoPage);
            keyRelease(Qt.Key_Return);
            wait(20);compare(stage.ordinary,0);
        }
    }
}
