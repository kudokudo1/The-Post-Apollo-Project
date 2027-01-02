import QtQuick
import QtTest
import Quickshell
import Quickshell.Io
import qs.services.time
import qs.services.favorites
import "widgets"

// Actual Angel pane and read-only synthetic journal loaded before mounting.
ShellRoot {
    id:h
    property bool seeded:false
    property int phase:0
    property int ticks:0
    property real priorY:0
    property real expectedY:0
    property string selected:""
    property string favoritesBefore:""
    TestEvent{id:pointer}
    function need(ok,msg){if(!ok)throw Error(msg)}
    function find(item,name){
        if(!item)return null
        if(item.objectName===name)return item
        for(const child of item.children??[]){const hit=find(child,name);if(hit)return hit}
        return null
    }
    function rowControl(view,role){
        for(const row of view.contentItem.children){
            if(!String(row.objectName).startsWith("angelHistoryEntry_"))continue
            const p=row.mapToItem(view,0,0)
            if(p.y<0||p.y+row.height>view.height)continue
            const id=String(row.objectName).slice("angelHistoryEntry_".length)
            const button=find(row,"angelHistory"+role+"_"+id)
            if(button&&button.visible)return button
        }
        return null
    }
    function wheel(button,view,rail,delta){
        need(button,"mounted wheel target")
        priorY=view.contentY
        const step=rail.systemWheelStep()
        expectedY=Math.max(rail.contentStart,Math.min(rail.contentEnd,priorY-delta/120*step))
        pointer.mouseMove(button,button.width/2,button.height/2,20,Qt.NoButton,Qt.NoModifier)
        need(pointer.mouseWheel(button,button.width/2,button.height/2,Qt.NoButton,Qt.NoModifier,0,delta,0),"actual wheel")
    }
    function checkWheel(view,which){
        need(Math.abs(view.contentY-expectedY)<.6,
            which+" moves exactly one canonical step: before="+priorY+" actual="+view.contentY+" expected="+expectedY)
        need(scene.item.selectedId===selected&&scene.item.editingNoteId===""
            &&JSON.stringify(FavoritesDefaultStore.favoriteKeys)===favoritesBefore,
            "wheel must not select, favorite or open note")
    }
    function drag(rail,y){
        const x=rail.width/2,start=rail.handleY()+rail.activeHandleExtent()/2
        need(pointer.mousePress(rail,x,start,Qt.LeftButton,Qt.NoModifier,0),"real rail thumb press")
        pointer.mouseMove(rail,x,(start+y)/2,30,Qt.LeftButton,Qt.NoModifier)
        pointer.mouseMove(rail,x,y,30,Qt.LeftButton,Qt.NoModifier)
        pointer.mouseRelease(rail,x,y,Qt.LeftButton,Qt.NoModifier,0)
    }
    Process {
        running:true
        command:["/usr/bin/python3","-I","-B","-c","import json,os,pathlib,sys\np=pathlib.Path(sys.argv[1]).resolve();x=pathlib.Path(os.environ['XDG_DATA_HOME']).resolve();assert p==x or x in p.parents\np.mkdir(parents=True,exist_ok=True)\nrows=[dict(id='a'+str(i),digits=str(300+i),observedAtMs=1793802120000+i,displayTime='3:47 PM',zoneId='UTC',utcOffsetMinutes=0,displayCalibrationMs=0,captureMode='manual',errMarked=False) for i in range(1,61)]\nf=p/'angel-observations-v1.json'; f.write_text(json.dumps(dict(version=1,nextId=61,observations=rows))+'\\n');(p/'fixture-original-journal.json').write_bytes(f.read_bytes())",Quickshell.dataDir]
        onExited:(code,status)=>{if(code!==0||status!==0){console.error("ANGEL_HISTORY_WHEEL_FAIL seed");Qt.exit(1);return}h.seeded=true}
    }
    Window {
        width:420;height:720;visible:h.seeded
        Loader{id:scene;anchors.fill:parent;active:h.seeded;sourceComponent:AngelPane{currentEpochMs:Date.now()}}
    }
    Timer {
        interval:140;repeat:true;running:true
        onTriggered:{
            try{
                h.need(++h.ticks<80,"timeout "+h.phase)
                if(!h.seeded||!scene.item)return
                const view=h.find(scene.item,"angelHistoryList"),rail=h.find(scene.item,"angelHistoryScrollRail")
                if(!view||!rail||!rail.visible||AngelObservationsStore.total!==60||!FavoritesDefaultStore.canEdit)return
                if(h.phase===0){
                    const b=h.rowControl(view,"Select");if(!b)return
                    h.selected=scene.item.selectedId;h.favoritesBefore=JSON.stringify(FavoritesDefaultStore.favoriteKeys)
                    h.wheel(b,view,rail,-120);h.phase++;return
                }
                if(h.phase===1){
                    h.checkWheel(view,"row body");h.wheel(h.rowControl(view,"Favorite"),view,rail,-120);h.phase++;return
                }
                if(h.phase===2){
                    h.checkWheel(view,"favorite button");h.wheel(h.rowControl(view,"Note"),view,rail,-120);h.phase++;return
                }
                if(h.phase===3){
                    h.checkWheel(view,"note button")
                    const b=h.rowControl(view,"Select");h.need(b,"visible click target")
                    const id=String(b.objectName).slice("angelHistorySelect_".length)
                    pointer.mouseClick(b,b.width/2,b.height/2,Qt.LeftButton,Qt.NoModifier,0)
                    h.need(scene.item.selectedId===id,"row selection still works")
                    h.selected=id;h.drag(rail,rail.height-1);h.phase++;return
                }
                if(h.phase===4){
                    h.need(Math.abs(view.contentY-rail.contentEnd)<.6,"thumb reaches exact bottom")
                    h.wheel(h.rowControl(view,"Select"),view,rail,-120);h.phase++;return
                }
                if(h.phase===5){
                    h.checkWheel(view,"bottom containment");h.drag(rail,1);h.phase++;return
                }
                if(h.phase===6){
                    h.need(Math.abs(view.contentY-rail.contentStart)<.6,"thumb reaches exact top")
                    h.wheel(h.rowControl(view,"Select"),view,rail,120);h.phase++;return
                }
                if(h.phase===7){
                    h.checkWheel(view,"top containment");h.wheel(rail,view,rail,-120);h.phase++;return
                }
                h.checkWheel(view,"rail wheel unchanged")
                h.need(AngelObservationsStore.total===60&&AngelObservationsStore.writable,"no journal mutation")
                console.info("ANGEL_HISTORY_WHEEL_NATIVE_PASS");Qt.exit(0)
            }catch(e){console.error("ANGEL_HISTORY_WHEEL_FAIL",e,e.stack);Qt.exit(1)}
        }
    }
}
