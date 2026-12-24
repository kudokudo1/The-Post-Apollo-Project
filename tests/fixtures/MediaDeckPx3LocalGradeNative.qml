import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot {
    id: test
    TestEvent { id: pointer }
    MediaDeckW { id: deck; menuOpen: true; selectedOutput: Quickshell.screens[0]; panelWidth: 360; panelLeftMargin: 200; splitHifiPlayers: false; contextTrayManualOpen: true; anchors.top: true; anchors.left: true }
    property int phase: 0
    property int ticks: 0
    function find(p,n) { if (!p) return null; if (p.objectName===n) return p; for(const c of p.children??[]) { const hit=find(c,n); if(hit) return hit; } return null; }
    function need(ok,why) { if(!ok) throw Error(why); }
    Timer { id: sequence; running:true; repeat:true; interval:200
        onTriggered: try {
            if (++test.ticks>120) throw Error("timeout phase "+test.phase);
            const root=deck.contentItem, picture=test.find(root,"mediaDeckTrayLocalPicture"), faders=test.find(root,"mediaDeckTrayPictureFaders");
            const soul=test.find(root,"managedSoulInformation"), video=test.find(root,"mediaDeckTinyVideo");
            if (!picture || !faders || !video) return;
            if (test.phase===0) {
                if (!faders.canAdjust) return;
                test.need(!video.selected && !picture.layer.enabled,"neutral no-disc preview");
                deck.setTrayPictureGrade(0,35); deck.setTrayPictureGrade(1,-40); deck.setTrayPictureGrade(2,25);
                test.need(picture.layer.enabled && deck.contextTrayActiveGrade.x===35,"grade HI-FI idle display");
                deck.setContextTraySource(3); test.phase++;
            } else if (test.phase===1) {
                if (!soul?.visible) return;
                test.need(faders.canAdjust && picture.layer.enabled && deck.contextTrayActiveGrade.y===-40,"Soul picture grade persists without disc");
                test.need(!video.selected && !video.adjacentAperture && video.displayGrade.x===0,"Soul is not a video connection");
                deck.contextTrayDisplayPosition=1; test.phase++;
            } else if(test.phase===2) {
                test.need(faders.solo && !picture.layer.enabled && deck.contextTrayActiveGrade.x===0,"independent solo setting");
                deck.setTrayPictureGrade(2,45); deck.contextTrayGradeBypass=true; test.phase++;
            } else if(test.phase===3) {
                test.need(!faders.canAdjust && !picture.layer.enabled && deck.contextTrayActiveGrade.z===0,"bypass retires shader");
                deck.contextTrayGradeBypass=false; test.phase++;
            } else if(test.phase===4) {
                test.need(faders.canAdjust && picture.layer.enabled && deck.contextTrayActiveGrade.z===45,"bypass preserves chosen value");
                const label=test.find(faders,"mediaDeckTrayPictureLabel2");
                test.need(!!label,"missing brightness reset cap");
                pointer.mouseClick(label,label.width/2,label.height/2,Qt.LeftButton,Qt.NoModifier,0); test.phase++;
            } else {
                test.need(deck.contextTrayActiveGrade.z===0 && !picture.layer.enabled,"real brightness reset returns neutral");
                deck.contextTrayDisplayPosition=0;
                test.need(deck.contextTrayActiveGrade.x===35 && picture.layer.enabled,"linked grade restored");
                sequence.running=false; console.info("PX3_LOCAL_GRADE_NATIVE_PASS"); Qt.exit(0);
            }
        } catch(e) { sequence.running=false; console.error("PX3_LOCAL_GRADE_NATIVE_FAIL",String(e)); Qt.exit(1); }
    }
}
