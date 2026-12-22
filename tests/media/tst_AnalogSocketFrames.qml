import QtQuick
import QtTest
import "../../widgets"
import "../../widgets/MediaDeckCordGeometry.js" as Cord

Item {
    id: stage
    width: 500; height: 400
    function project(socket,x,y) { return Cord.mountedPoint(socket,stage,x,y); }
    Item {
        id: mount
        width: 120; height: 70; x: 50; y: 90
        transformOrigin: Item.TopLeft
        MediaDeckJackSocket { id: jack; x:20; y:15; horizontal:true; artworkSource:"" }
        MediaDeckJackSocket {
            id: reflected
            x:20; y:15; artworkSource:""
            contactOutward: Qt.point(1,0)
            contactCenter: Qt.point(width-paintedLeftLip,height/2)
            transform: Scale { origin.x: reflected.width/2; xScale:-1 }
        }
        MediaDeckPx3AntennaHardware {
            id: antenna
            x:20; y:15; width:40; height:64; part:"fixed"
        }
    }
    readonly property var jackFrame: Cord.mountedSocketFrame(jack,jack.contactCenter,project)
    readonly property var reflectedFrame: Cord.mountedSocketFrame(reflected,reflected.contactCenter,project)
    readonly property var antennaFrame: Cord.mountedSocketFrame(antenna,antenna.contactCenter,project)
    readonly property point antennaTip: project(antenna,antenna.seatedContact.x,antenna.seatedContact.y)
    TestCase {
        name:"AnalogSocketFrames"
        function normalize(angle) { return (angle+540)%360-180; }
        function test_motion() {
            for (const scale of [.4,1,1.6])
                for (const degrees of [0,90,180,270])
                    for (const x of [50,133]) {
                        mount.x=x; mount.rotation=degrees; mount.scale=scale;
                        const r=degrees*Math.PI/180, c=Math.cos(r), s=Math.sin(r);
                        compare(normalize(jackFrame.angle-degrees),0);
                        compare(normalize(reflectedFrame.angle-degrees),90);
                        compare(normalize(antennaFrame.angle-degrees),90);
                        fuzzyCompare(antennaFrame.point.x,x+scale*(54*c-71*s),.001);
                        fuzzyCompare(antennaFrame.point.y,90+scale*(54*s+71*c),.001);
                        fuzzyCompare(antennaTip.x-antennaFrame.point.x,scale*(.85*c-.70*s),.001);
                        fuzzyCompare(antennaTip.y-antennaFrame.point.y,scale*(.85*s+.70*c),.001);
                    }
        }
    }
}
