import QtQuick
import QtTest
import "../../widgets"

Item {
    id: surface
    width:320; height:165
    Rectangle { anchors.fill:parent; color:"#2c2c36" }
    MediaDeckJackSocket { x:38.7; y:45; width:17.6; height:4.8; horizontal:true }
    MediaDeckRcaBank {
        id: bank
        analogRight:56.3; nextHardwareLeft:249.6; chassisWidth:289; socketWidth:17.6; socketHeight:4.8; y:45
    }
    Row {
        id: plugs; x: bank.x; spacing: 6; y:61
        MediaDeckRcaConnector { id: red; channel:"right"; plugFace:true }
        MediaDeckRcaConnector { id: yellow; channel:"video"; plugFace:true }
        MediaDeckRcaConnector { id: white; channel:"left"; plugFace:true }
    }
    Row {
        id: seatedPlugs; x: bank.x; spacing: 6; y:112
        MediaDeckRcaConnector { id: seated; channel:"right"; plugFace:true; seated:true }
        MediaDeckRcaConnector { channel:"video"; plugFace:true; seated:true }
        MediaDeckRcaConnector { channel:"left"; plugFace:true; seated:true }
    }
    TestCase {
        name:"TrayRcaOffscreen"; when:windowShown
        function test_draw() {
            tryCompare(bank,"visible",true);
            fuzzyCompare(bank.x,61.3,.001);
            fuzzyCompare(bank.width,73.6,.001);
            compare(red.width,24);
            compare(red.plugShoulder,10);
            wait(150);
            const painted=grabImage(surface);
            const background=painted.pixel(61,112);
            verify(painted.red(73,63)>120,"silver center pin visible loose");
            verify(painted.red(69,68)>100,"at least one crown prong visible loose");
            compare(painted.pixel(73,114),background,"no seated pin");
            compare(painted.pixel(69,119),background,"no seated plug shield");
            const r=painted.red(73,63), g=painted.green(73,63), b=painted.blue(73,63);
            verify(Math.abs(r-g)<25 && Math.abs(g-b)<25,"neutral silver contact");
            verify(painted.red(72,80)>painted.green(72,80)*1.35,"red grip");
            compare(painted.pixel(72,131),painted.pixel(72,80),"same grip remains when seated");
            verify(painted.green(102,80)>painted.green(72,80),"yellow body");
            verify(painted.blue(132,80)>painted.blue(102,80),"white body");
        }
    }
}
