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
        function sample(item,t) {
            waitForRendering(panel);
            const image=grabImage(panel);
            const point=item.mapToItem(panel,Math.round((item.width-1)*t),1);
            const value=image.pixel(Math.round(point.x),Math.round(point.y));
            return [value.r,value.g,value.b].map(v=>Math.round(v*255));
        }
        function test_semantic_scale_pixels_and_scope() {
            panel.width=120; panel.grade=Qt.vector3d(0,0,0);
            panel.adjustmentAvailable=true; panel.solo=false;
            writes=[];
            const hue=named(panel,"mediaDeckTrayPictureFader0");
            const sat=named(panel,"mediaDeckTrayPictureFader1");
            const bri=named(panel,"mediaDeckTrayPictureFader2");
            const scales=[hue,sat,bri].map(f=>named(f,"selectorHorizontalSemanticTrack"));
            for (const fader of [hue,sat,bri]) {
                const track=named(fader,"selectorHorizontalTrack");
                const rail=named(fader,"selectorHorizontalSemanticTrack");
                const mid=named(fader,"selectorHorizontalNeutralMark");
                verify(rail.visible && mid.visible);
                compare(rail.x,track.lead);
                compare(rail.width,track.travel);
                verify(Math.abs(mid.x-(track.lead+track.travel/2))<=1);
                verify(!named(fader,"selectorHorizontalProgressFill").visible);
                compare(fader.accentColor,Components.Colors.magenta);
            }
            const green=sample(scales[0],1/6), red=sample(scales[0],.44), blue=sample(scales[0],5/6);
            verify(green[1]>green[0]*2 && green[1]>green[2]*2,"actual hue green stop");
            verify(red[0]>red[1]*2 && red[0]>red[2]*2,"actual hue neutral swatch");
            verify(blue[2]>blue[0]*2 && blue[2]>blue[1]*2,"actual hue blue stop");
            const inactiveS=sample(scales[1],.9), inactiveB=sample(scales[2],.9);
            // The unused portion should be the genuine unpowered/recessed rail,
            // not another bright gradient or a rescaled full-color gradient.
            panel.adjustmentAvailable=false;
            compare(sample(scales[1],.9),inactiveS);
            compare(sample(scales[2],.9),inactiveB);
            panel.adjustmentAvailable=true;
            panel.grade=Qt.vector3d(0,100,100);
            const muted=sample(scales[1],.1), vivid=sample(scales[1],.9);
            verify(muted[0]-muted[1]<40 && vivid[0]-vivid[1]>160,"desaturated to vivid");
            panel.grade=Qt.vector3d(40,100,100); wait(20);
            const changed=sample(scales[1],.9);
            verify(changed[2]>vivid[2]+120,"saturation really follows selected hue shift");
            const dark=sample(scales[2],.1), light=sample(scales[2],.9);
            verify(dark[0]<70 && light[0]>200 && dark[0]===dark[1] && light[0]===light[2],"dark to bright");
            for (const level of [-100,-50,0,50,100]) {
                panel.grade=Qt.vector3d(40,level,level);
                for (const fader of [sat,bri]) {
                    const track=named(fader,"selectorHorizontalTrack");
                    const clip=named(fader,"selectorHorizontalSemanticClip");
                    verify(clip.clip);
                    verify(Math.abs(clip.width-(track.lead+track.travel*(level+100)/200))<.1);
                    compare(named(fader,"selectorHorizontalSemanticTrack").width,track.travel);
                }
                const hueClip=named(hue,"selectorHorizontalSemanticClip");
                verify(!hueClip.clip);
                compare(hueClip.width,named(hue,"selectorHorizontalTrack").width);
            }
            panel.solo=true;
            compare(hue.accentColor,Components.Colors.cyan);
            verify(scales.every(s=>s.visible),"solo keeps semantic paint");
            panel.adjustmentAvailable=false;
            verify(scales.every(s=>!s.visible),"disabled hides semantic scale");
            verify(!named(hue,"selectorHorizontalNeutralMark").visible);
            verify(named(hue,"selectorMetalHorizontalCut").visible && named(hue,"selectorHorizontalThinMetalGrip").visible);
            verify(!named(original,"selectorHorizontalSemanticTrack"),"other STEP does not construct semantic art");
            compare(writes.length,0,"art and mode never change actual grade");
            panel.adjustmentAvailable=true;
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
