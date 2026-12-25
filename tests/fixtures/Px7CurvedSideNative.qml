import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot {
    id: witness
    TestEvent {id:pointer}
    MediaDeckW {
        id:deck; menuOpen:true; selectedOutput:Quickshell.screens[0]
        panelWidth:Number(Quickshell.env("PA_SIDE_WIDTH")||"360");sizeTick:Quickshell.env("PA_SIDE_WIDTH")==="360"?0:67;panelLeftMargin:550
        splitHifiPlayers:false;rightSidePanelOpen:true;recorderLiveMode:false
        anchors.top:true;anchors.left:true
    }
    function find(p,n){if(!p)return null;if(p.objectName===n)return p;for(const c of p.children??[]){const hit=find(c,n);if(hit)return hit;}return null;}
    function need(ok,why){if(!ok)throw Error(why);}
    function checkRow(row,cap){
        need(row && row.visible && row.width>0 && row.height>0 && row.opacity>.9,"missing visible projected row");
        const transform=row.transform[0], frame=transform?.frame;
        need(frame?.outline?.length===32 && transform.surfaceOpacity>.9,"missing real spherical perimeter");
        const p=[frame.outline[0],frame.outline[4],frame.outline[8]];
        need(Math.abs(p[1].y-(p[0].y+p[2].y)/2)>.5,"menu edge did not commit to curve");
        const ink=find(row,"mediaDeckPx7OrbCurvedInk");
        need(ink?.curved && ink.glyphs.length>2,"actual labels lack separate native graphic tangents");
        need(frame.screen.every(p=>Math.hypot(p.x,p.y)>cap+.75),"side row touches cap");
        need(transform.contains(Qt.point(row.width/2,row.height/2)),"real native center lost curved hit");
    }
    Timer {id:timer;interval:240;repeat:true;running:true
        property int phase:0
        property int ticks:0
        onTriggered:try {
            need(++ticks<100,"timeout "+phase);
            const mic=find(deck.contentItem,"mediaDeckRecorderMicPickerButton");
            const menu=deck.px7TopMenu;
            if(!deck.recorderControlsReady||!mic?.enabled)return;
            if(phase===0){pointer.mouseClick(mic,mic.width/2,mic.height/2,Qt.LeftButton,Qt.NoModifier,0);phase++;return;}
            if(!menu||menu.orbInMotion||!menu.glassSettled)return;
            if(phase===1){
                const face=menu.activeMicrophoneMenu;
                if(!menu.orbMicMode||!face?.enabled)return;
                need(deck.modelWidth===Number(Quickshell.env("PA_SIDE_WIDTH")||"360"),"wrong actual deck width");
                need(!!face.orbSurface,"actual Mic menu lacks shared spherical skin");
                const rows=[0,1,2].map(i=>find(face,"mediaDeckRecorderInputChoice_"+i));
                if(rows.some(row=>!row))return;
                for(const row of rows)checkRow(row,menu.orbMenuCapRadius);
                const cap=menu.topLidCap;
                const center=face.mapFromItem(cap,cap.width/2,cap.height/2);
                need(!face.controlAt(center),"fixed cap was hijacked by settings");
                const row=rows[1],at=face.mapFromItem(row,row.width/2,row.height/2);
                need(face.controlAt(at),"trackball doesn't yield to real projected control");
                pointer.mouseClick(row,row.width/2,row.height/2,Qt.LeftButton,Qt.NoModifier,0);phase++;return;
            }
            if(phase===2){
                need(deck.recorderInputPosition===1 && !menu.orbMicMode,"projected actual source row did not select playback/return");
                console.warn("PX7_CURVED_MIC_NATIVE_PASS",deck.panelWidth);timer.running=false;Qt.quit();
            }
        }catch(e){console.error("PX7_CURVED_MIC_NATIVE_FAIL",String(e));Qt.exit(1);}
    }
}
