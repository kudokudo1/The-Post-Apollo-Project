import QtQuick
import QtTest
import "../../widgets"
import "../../widgets/CredenzaMediaSlotPolicy.js" as TopSlot
Item {
    width:560;height:420
    property int ejects:0
    property var exact:({kind:"cd",diameter:110,media:{kind:"voice-o-graph",caption:"FIXTURE"},label:"FIXTURE"})
    MediaDeckOpticalSourceCartridge {
        id:slot
        x:100;y:210;width:120
        outwardUp:true;seatExposureLimit:100
        onEjectRequested:packet=>{tests.compare(packet,exact);ejects++}
    }
    TestCase {
        id:tests
        name:"CredenzaCenteredMouth"
        when:windowShown
        function test_centerAndFit() {
            for (const width of [120,258]) {
                slot.width=width;slot.packet=null;wait(30);
                const opening=findChild(slot,"mediaDeckCartridgeDarkOpening");
                verify(opening && opening.visible);
                compare(opening.width,slot.openingWidth);
                fuzzyCompare(slot.mouthCenter.x,slot.x+opening.x+opening.width/2,.01);
                fuzzyCompare(slot.mouthCenter.y,slot.y+opening.y+opening.height/2,.01);
                const point=slot.mouthCenter,d=width===120?110:195;
                const port={point,visible:true,aperture:slot.openingWidth};
                verify(TopSlot.canReceive(port,Qt.rect(point.x-d/2,point.y-d/2,d,d),d,true));
                verify(!TopSlot.canReceive(port,Qt.rect(point.x-d/2+34,point.y-d/2,d,d),d,true));
                verify(!TopSlot.canReceive(port,Qt.rect(point.x-d/2,point.y-d/2+23,d,d),d,true));
                exact={kind:"cd",diameter:d,media:{kind:"voice-o-graph",caption:"FIXTURE"},label:"FIXTURE"};
                slot.packet=exact;wait(30);
                const count=ejects;
                mouseClick(slot,point.x-slot.x,point.y-slot.y,Qt.RightButton);
                compare(ejects,count+1);
            }
            slot.outwardUp=false;wait(30);
            verify(!findChild(slot,"mediaDeckCartridgeDarkOpening").visible);
        }
    }
}
