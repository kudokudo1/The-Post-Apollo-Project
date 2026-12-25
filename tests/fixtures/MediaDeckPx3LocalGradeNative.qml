import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot {
    id: test
    TestCase { id: pointer; when:false }
    MediaDeckW { id: deck; menuOpen: true; selectedOutput: Quickshell.screens[0]; panelWidth: 360; panelLeftMargin: 200; splitHifiPlayers: false; contextTrayManualOpen: true; anchors.top: true; anchors.left: true }
    property int phase: 0
    property int ticks: 0
    function find(p,n) { if (!p) return null; if (p.objectName===n) return p; for(const c of p.children??[]) { const hit=find(c,n); if(hit) return hit; } return null; }
    function need(ok,why) { if(!ok) throw Error(why); }
    function semanticRails(faders,expected) {
        for(let i=0;i<3;i++) {
            const fader=find(faders,"mediaDeckTrayPictureFader"+i);
            need(find(fader,"selectorHorizontalSemanticTrack")?.visible===expected,
                "semantic rail visibility "+i);
            need(find(fader,"selectorHorizontalNeutralMark")?.visible===expected,
                "semantic neutral marker "+i);
            need(find(fader,"selectorMetalHorizontalCut")?.visible,"molded rail lost "+i);
            const track=find(fader,"selectorHorizontalTrack");
            const clip=find(fader,"selectorHorizontalSemanticClip");
            need(!!clip && clip.clip===(i!==0),"wrong hue/fill policy "+i);
            need(Math.abs(clip.width-(i===0 ? track.width : track.lead+track.logicalX))<.1,
                "semantic paint not tied to actual grip "+i);
        }
    }
    Timer { id: sequence; running:true; repeat:true; interval:200
        onTriggered: try {
            if (++test.ticks>120) throw Error("timeout phase "+test.phase);
            const root=deck.contentItem, picture=test.find(root,"mediaDeckTrayLocalPicture"), faders=test.find(root,"mediaDeckTrayPictureFaders");
            const soul=test.find(root,"managedSoulInformation"), video=test.find(root,"mediaDeckTinyVideo");
            if (!picture || !faders || !video) return;
            if (test.phase===0) {
                if (!faders.canAdjust) return;
                test.semanticRails(faders,true);
                test.need(!video.selected && !picture.layer.enabled,"neutral no-disc preview");
                test.need(test.find(root,"mediaDeckContextTrayGrip")?.text==="PX//3","wrong visible PX3 bezel");
                deck.setTrayPictureGrade(0,35); deck.setTrayPictureGrade(1,-40); deck.setTrayPictureGrade(2,25);
                test.need(picture.layer.enabled && deck.contextTrayActiveGrade.x===35,"grade HI-FI idle display");
                test.semanticRails(faders,true);
                deck.setContextTraySource(3); test.phase++;
            } else if (test.phase===1) {
                if (!soul?.visible) return;
                test.need(faders.canAdjust && picture.layer.enabled && deck.contextTrayActiveGrade.y===-40,"Soul picture grade persists without disc");
                test.need(!video.selected && !video.adjacentAperture && video.displayGrade.x===0,"Soul is not a video connection");
                deck.contextTrayDisplayPosition=1; test.phase++;
            } else if(test.phase===2) {
                test.semanticRails(faders,true);
                test.need(faders.solo && !picture.layer.enabled && deck.contextTrayActiveGrade.x===0,"independent solo setting");
                deck.setTrayPictureGrade(2,45); deck.contextTrayGradeBypass=true; test.phase++;
            } else if(test.phase===3) {
                test.semanticRails(faders,false);
                test.need(!faders.canAdjust && !picture.layer.enabled && deck.contextTrayActiveGrade.z===0,"bypass retires shader");
                const disabled=test.find(faders,"mediaDeckTrayPictureFader2");
                pointer.mouseClick(disabled,disabled.width/2,disabled.height/2,Qt.MiddleButton);
                test.need(deck.contextTraySoloGrade.z===45,"bypassed slider reset changed hidden grade");
                deck.contextTrayGradeBypass=false; test.phase++;
            } else if(test.phase===4) {
                test.semanticRails(faders,true);
                test.need(faders.canAdjust && picture.layer.enabled && deck.contextTrayActiveGrade.z===45,"bypass preserves chosen value");
                const label=test.find(faders,"mediaDeckTrayPictureFader2");
                test.need(!!label,"missing brightness reset cap");
                pointer.mouseClick(label,label.width/2,label.height/2,Qt.MiddleButton,Qt.NoModifier,0); test.phase++;
            } else {
                test.need(deck.contextTrayActiveGrade.z===0 && !picture.layer.enabled,"real brightness reset returns neutral");
                deck.contextTrayDisplayPosition=0;
                test.need(deck.contextTrayActiveGrade.x===35 && picture.layer.enabled,"linked grade restored");
                for(let i=0;i<3;i++) {
                    const fader=test.find(faders,"mediaDeckTrayPictureFader"+i);
                    pointer.mouseClick(fader,fader.width/2,fader.height/2,Qt.MiddleButton);
                    test.need([deck.contextTrayActiveGrade.x,deck.contextTrayActiveGrade.y,deck.contextTrayActiveGrade.z][i]===0,
                        "linked channel "+i+" did not reset");
                }
                test.need(deck.contextTraySoloGrade.z===0 && !picture.layer.enabled,"independent linked neutral");
                // Disconnected volume is unavailable; no audio output is created.
                const volume=test.find(root,"mediaDeckTrayAudioVolumeFader");
                test.need(!volume.enabledSlider,"fixture unexpectedly owns audio route");
                pointer.mouseClick(volume,volume.width/2,volume.height/2,Qt.MiddleButton);
                test.need(!video.hdmiMonitorDeviceId,"middle created an audio target");
                sequence.running=false; console.info("PX3_LOCAL_GRADE_NATIVE_PASS"); Qt.exit(0);
            }
        } catch(e) { sequence.running=false; console.error("PX3_LOCAL_GRADE_NATIVE_FAIL",String(e)); Qt.exit(1); }
    }
}
