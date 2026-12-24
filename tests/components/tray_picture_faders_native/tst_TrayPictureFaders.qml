import QtQuick
import QtTest
import "../../../components" as Components
import "../../../widgets" as Widgets

Item {
    width: 340; height: 210
    property var writes: []
    Widgets.MediaDeckTrayPictureFaders {
        id: panel
        x: 70; y: 90; width: 72; height: 36
        solo: true; adjustmentAvailable: true
        grade: Qt.vector3d(-40, 0, 40)
        material: ({base:"#211B29",highlight:"#907B9D",edge:"#584363", recess:"#0B0610",
                    shallowSliderBevel:true,solidUnpowered:true})
        onAdjust: (channel,value) => {
            writes.push([channel,value]);
            const next=[grade.x,grade.y,grade.z]; next[channel]=value;
            grade=Qt.vector3d(next[0],next[1],next[2]);
        }
    }
    Components.SelectorSlider {
        id: original
        x: 70; y: 140; width: panel.width-panel.labelGutter; height: (panel.height-2)/3
        selectorProfile: "step"
        horizontalLayout: true
        horizontalTrackInset: 1
        responsiveHardware: true
        responsiveThumbMinLength: 9
        minimumValue: -100
        maximumValue: 100
        valueStep: 5
    }
    TestCase {
        name: "TrayPictureFaders"
        when: windowShown
        function named(parent,name) {
            if (parent.objectName===name) return parent;
            for (let i=0;i<parent.children.length;++i) {
                const found=named(parent.children[i],name);
                if (found) return found;
            }
            return null;
        }
        function test_geometry_and_direction() {
            for (const span of [42,76]) {
                panel.width=span+panel.labelGutter;
                for (let i=0;i<3;++i) {
                    const fader=named(panel,"mediaDeckTrayPictureFader"+i);
                    const label=named(panel,"mediaDeckTrayPictureLabel"+i);
                    const track=named(fader,"selectorHorizontalTrack");
                    const grip=named(fader,"selectorHorizontalThinMetalGrip");
                    const cut=named(fader,"selectorMetalHorizontalCut");
                    verify(cut.visible && grip.visible);
                    compare(grip.width,grip.height);
                    verify(grip.width < track.thumbWidth);
                    compare(cut.width,5);
                    compare(cut.height,track.travel);
                    compare(cut.rotation,90);
                    compare(fader.x,0);
                    compare(panel.labelGutter,13);
                    compare(label.pixelSize,9);
                    verify(label.sharpDeepCut);
                    compare(fader.width,span);
                    compare(label.x,fader.x+fader.width);
                    compare(named(original,"selectorHorizontalTrack").travel,track.travel);
                    verify(!named(fader,"selectorHorizontalTick"));
                }
            }
        }
        function test_drag_reset_and_disabled_ink() {
            panel.width=72; panel.adjustmentAvailable=true;
            panel.grade=Qt.vector3d(-40,0,40);
            writes=[];
            const fader=named(panel,"mediaDeckTrayPictureFader1");
            const label=named(panel,"mediaDeckTrayPictureLabel1");
            const track=named(fader,"selectorHorizontalTrack");
            mousePress(track,track.width/2,track.height/2,Qt.LeftButton);
            mouseMove(track,track.width-2,track.height/2);
            mouseRelease(track,track.width-2,track.height/2,Qt.LeftButton);
            verify(writes.length===1 && writes[0][0]===1 && writes[0][1]>75);
            compare(panel.grade.x,-40); compare(panel.grade.z,40);
            mouseClick(track,track.width/2,track.height/2,Qt.MiddleButton);
            compare(panel.grade.y,0);
            compare(panel.grade.x,-40); compare(panel.grade.z,40);
            const countAfterMiddle=writes.length;
            mouseClick(track,track.width/2,track.height/2,Qt.MiddleButton);
            compare(writes.length,countAfterMiddle);
            panel.grade=Qt.vector3d(-40,25,40);
            mouseClick(label,label.width/2,label.height/2,Qt.LeftButton);
            compare(panel.grade.y,0);
            const count=writes.length;
            panel.adjustmentAvailable=false;
            const grip=named(fader,"selectorHorizontalThinMetalGrip");
            const cut=named(fader,"selectorMetalHorizontalCut");
            verify(grip.visible && cut.visible);
            compare(grip.opacity,1); compare(grip.parent.opacity,1); compare(cut.opacity,1);
            mouseClick(track,track.width-2,track.height/2,Qt.LeftButton);
            mouseClick(track,track.width/2,track.height/2,Qt.MiddleButton);
            mouseClick(label,label.width/2,label.height/2,Qt.LeftButton);
            compare(writes.length,count);
            compare(panel.grade.y,0);
        }
    }
}
