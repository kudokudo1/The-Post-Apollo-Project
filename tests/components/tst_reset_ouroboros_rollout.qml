import QtQuick
import QtTest
import "../../components" as C
import "../../widgets" as W
Item {
    id:root;width:660;height:600
    Rectangle {anchors.fill:parent;color:C.Colors.dark}
    property int mixedClicks:0
    property int modeClicks:0
    property int menuClicks:0
    property int timeClicks:0
    property int mechanicsClicks:0
    C.ResetButton {id:mixed;x:10;y:10;width:120;height:28;label:resetArtworkEnabled?"RESET":"LAP";onLeftClicked:root.mixedClicks++}
    C.ModeButton {id:mode;x:140;y:10;width:120;height:28;resetArtwork:true;textOnly:true;labelText:"RETRY";onTriggered:root.modeClicks++}
    W.SoulMenuCommandRow {id:menu;x:270;y:10;width:230;height:26;resetArtwork:true;labelText:"Reset Display";hotkeyHint:"Ctrl+0";onTriggered:root.menuClicks++}
    W.TimeActionButton {id:clock;x:10;y:50;width:34;height:30;resetArtwork:true;label:"RESET";actionRole:"cancel";onLeftClicked:root.timeClicks++}
    W.CreationStationButtonMechanics {
        id:mechanics;x:10;y:90;width:280
        family:"mode";settings:({});specimen:({height:32});eventCounts:({})
        onResetRequested:root.mechanicsClicks++
    }
    Rectangle {id:neutral;x:610;y:550;width:30;height:30;color:C.Colors.dark}
    TestCase {
        name:"ResetOuroborosRollout";when:windowShown
        function test_mixed_exact_state(){
            verify(findChild(mixed,"resetOuroborosArtwork"))
            mouseClick(mixed,60,14,Qt.LeftButton);compare(root.mixedClicks,1)
            mixed.resetArtworkEnabled=false;wait(20)
            verify(!findChild(mixed,"resetOuroborosArtwork"))
            verify(mixed.labelItem.visible);compare(mixed.labelItem.text,"LAP")
            mouseClick(mixed,60,14,Qt.LeftButton);compare(root.mixedClicks,2)
        }
        function test_mode_state_and_disabled(){
            const glyph=findChild(mode,"resetOuroborosArtwork")
            verify(glyph);compare(glyph.ink,mode.primaryColor)
            mouseMove(mode,60,14);wait(20);compare(glyph.ink,mode.hoverPrimaryColor)
            mousePress(mode,60,14,Qt.LeftButton);compare(glyph.ink,mode.pressedPrimaryColor)
            mouseRelease(mode,60,14,Qt.LeftButton);compare(root.modeClicks,1)
            mode.enabled=false;mouseClick(mode,60,14,Qt.LeftButton);compare(root.modeClicks,1)
        }
        function test_real_custom_menu_row(){
            const glyph=findChild(menu,"resetOuroborosArtwork")
            verify(glyph);compare(menu.labelFaceItem.text,"Reset Display")
            compare(menu.hintFaceItem.text,"Ctrl+0")
            verify(menu.labelFaceItem.x>menu.contentInset)
            mouseClick(menu,100,13,Qt.LeftButton);compare(root.menuClicks,1)
            menu.resetArtwork=false;wait(20)
            verify(!findChild(menu,"resetOuroborosArtwork"));compare(menu.labelFaceItem.x,menu.contentInset)
        }
        function test_time_role_and_actual_creation_station(){
            verify(findChild(clock,"resetOuroborosArtwork"))
            compare(clock.roleColor,C.Colors.red)
            mouseClick(clock,17,15,Qt.LeftButton);compare(root.timeClicks,1)
            clock.available=false;mouseClick(clock,17,15,Qt.LeftButton);compare(root.timeClicks,1)
            const reset=findChild(mechanics,"creationStationButtonResetMechanics")
            verify(reset&&findChild(reset,"resetOuroborosArtwork"))
            mouseClick(reset,reset.width/2,reset.height/2,Qt.LeftButton);compare(root.mechanicsClicks,1)
        }
    }
}
