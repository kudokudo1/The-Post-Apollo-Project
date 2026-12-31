import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import qs.components as Components
import "widgets"
import "widgets/SoulSnapGeometry.js" as Snap
ShellRoot {
    id:h
    property string phase:Quickshell.env("SOUL_SNAP_PHASE")||"write"
    property int step:0
    property int ticks:0
    property bool waiting:false
    property int modeIndex:0
    readonly property var modes:[2,3,4,9]
    property string saved:""
    property string preview:""
    property string firstGeometry:""
    property int marks:0
    TestEvent{id:pointer}
    SoulW{id:w;screen:Quickshell.screens[0];menuOpen:true;WlrLayershell.keyboardFocus:WlrKeyboardFocus.Exclusive;TestEvent{id:keys}}
    function find(item,name){if(!item)return null;if(item.objectName===name)return item;for(const c of item.children||[]){const q=find(c,name);if(q)return q}return null}
    function get(name){return find(w.contentItem,name)}
    function check(ok,why){if(!ok){console.error("SOUL_SNAP_PREVIEW_FAIL",step,why);waiting=true;Qt.callLater(()=>Qt.exit(1))}return ok}
    function click(i){return !!i&&i.visible&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    function arm(d,mode){return click(get("soulSnapMode_"+mode))&&d.snapGrid.mode===mode&&click(get("soulSnapReservedStar"))&&d.snapCalibration?.mode===mode}
    function move(v,x,y){const p=v.screenAt(x,y);return pointer.mouseMove(v,p.x,p.y,20,Qt.NoButton,Qt.NoModifier)}
    function lock(v,x,y){const p=v.screenAt(x,y);return pointer.mouseClick(v,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0)}
    function doubleLock(v,x,y){const p=v.screenAt(x,y);return pointer.mouseDoubleClickSequence(v,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0)}
    function geometry(){
        const g=get("soulSnapGuide");
        if(!g||!g.spec)return [];
        return Snap.guideSegments(g.spec,g.documentWidth,g.documentHeight,[g.offsetX/g.zoom,g.offsetY/g.zoom,(g.offsetX+g.width)/g.zoom,(g.offsetY+g.height)/g.zoom],g.zoom);
    }
    function capture(name,next){
        waiting=true;get("soulSnapGuide").grabToImage(img=>{
            if(!img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"))return h.check(false,"guide image capture");
            waiting=false;step=next;
        })
    }
    Timer{interval:180;repeat:true;running:true;onTriggered:{
        if(h.waiting)return;
        if(++h.ticks>240){h.check(false,"timeout");return}
        const d=w.layoutDraft,a=w.artboardDraft,v=h.get("soulWorkspaceViewport"),p=w.layoutPreferences;
        if(h.step===21){if(p.saving)return;if(!h.check(!p.dirty&&p.confirmedText===d.layoutSnapshotText,"actual local layout persisted"))return;console.info("SOUL_SNAP_PREVIEW_PASS write");Qt.quit()}
        if(!p.loaded||!v||!h.get("soulSnapRail"))return;
        if(h.phase==="read"){
            if(!h.check(p.ready&&d.snapGrid.mode===8&&d.snapGrid.perspective.points.length===5&&!d.snapCalibration,"cold exact five points without armed state"))return;
            console.info("SOUL_SNAP_PREVIEW_PASS read");Qt.quit();return;
        }
        if(h.step===0){a.boards={"square-1":{id:"square-1",x:500,y:500,width:300,height:300,metadata:{paperColor:null},skySeed:1,guideOpacity:40}};v.centerSelected();h.step++;return}
        if(h.step===1){
            if(h.modeIndex>=h.modes.length){h.step=5;return}
            if(!h.check(h.arm(d,h.modes[h.modeIndex]),"actual single guide and explicit star"))return;
            h.saved=JSON.stringify(d.snapGrid);h.move(v,680,630);h.step=2;return;
        }
        if(h.step===2){const lines=h.geometry();
            if(!h.check(lines.length>2&&JSON.stringify(d.snapGrid)===h.saved&&d.snapCalibration.ready,"actual single hover guide without commit"))return;
            h.preview=JSON.stringify(lines);h.lock(v,680,630);h.step=3;return;
        }
        if(h.step===3){
            if(!h.check(!d.snapCalibration&&JSON.stringify(h.geometry())===h.preview&&Qt.colorEqual(h.get("soulSnapGuide").anchorInk,Components.Colors.magenta)&&Snap.anchorPoints(h.get("soulSnapGuide").spec).length===(h.modes[h.modeIndex]===2?0:1),"single preview equals committed guide and real stored origin"))return;
            h.modeIndex++;h.step=1;return;
        }
        if(h.step===5){if(!h.check(h.arm(d,5),"circle star"))return;h.saved=JSON.stringify(d.snapGrid);h.move(v,620,630);h.step++;return}
        if(h.step===6){
            const lines=h.geometry();
            if(!h.check(lines.length>30&&d.snapCalibration.points.length===0&&JSON.stringify(d.snapGrid)===h.saved,"first center hover already previews rings"))return;
            h.firstGeometry=JSON.stringify(lines);h.capture("snap-circle-center",7);return;
        }
        if(h.step===7){h.lock(v,620,630);h.move(v,675,630);h.step++;return}
        if(h.step===8){const lines=h.geometry();
            if(!h.check(d.snapCalibration.points.length===1&&lines.length>30&&JSON.stringify(lines)!==h.firstGeometry&&JSON.stringify(d.snapGrid)===h.saved,"second point changes actual ring spacing without commit"))return;
            h.preview=JSON.stringify(lines);h.capture("snap-circle-radius",9);return;
        }
        if(h.step===9){h.lock(v,675,630);h.step++;return}
        if(h.step===10){
            if(!h.check(!d.snapCalibration&&JSON.stringify(h.geometry())===h.preview&&Snap.anchorPoints(h.get("soulSnapGuide").spec).length===2,"circle preview exactly equals commit with magenta anchors"))return;h.capture("snap-circle-committed",100);return;
        }
        if(h.step===100){
            h.saved=JSON.stringify(d.snapGrid);h.click(h.get("soulSnapReservedStar"));h.move(v,680,680);keys.keyClick(Qt.Key_Escape,Qt.NoModifier,0);h.step=11;return;
        }
        if(h.step===11){
            if(!h.check(!d.snapCalibration&&JSON.stringify(d.snapGrid)===h.saved,"Escape restores saved circle"))return;
            if(!h.check(h.arm(d,7),"arc star"))return;h.saved=JSON.stringify(d.snapGrid);h.move(v,590,650);h.step++;return;
        }
        if(h.step===12){if(!h.check(h.geometry().length>4&&d.snapCalibration.points.length===0,"first arc point previews curve"))return;h.lock(v,590,650);h.move(v,650,590);h.step++;return}
        if(h.step===13){if(!h.check(h.geometry().length>4&&d.snapCalibration.points.length===1,"second arc point previews curve"))return;h.lock(v,650,590);h.move(v,710,650);h.step++;return}
        if(h.step===14){if(!h.check(h.geometry().length>4&&d.snapCalibration.points.length===2&&JSON.stringify(d.snapGrid)===h.saved,"third arc point gives final tentative curve"))return;h.preview=JSON.stringify(h.geometry());h.capture("snap-arc-preview",15);return}
        if(h.step===15){h.lock(v,710,650);h.step++;return}
        if(h.step===16){if(!h.check(!d.snapCalibration&&JSON.stringify(h.geometry())===h.preview,"arc preview exactly equals final curve"))return;if(!h.check(h.arm(d,8),"Point star"))return;h.saved=JSON.stringify(d.snapGrid);h.move(v,560,560);h.step++;return}
        if(h.step===17){if(!h.check(h.geometry().length>4&&d.snapCalibration.points.length===0,"first point hover draws actual vanishing lines"))return;h.lock(v,560,560);h.lock(v,740,560);h.lock(v,650,690);h.lock(v,570,700);h.move(v,730,700);h.step++;return}
        if(h.step===18){if(!h.check(d.snapCalibration?.points.length===4&&h.geometry().length>100&&JSON.stringify(d.snapGrid)===h.saved,"four points staged plus fifth hover; still not committed"))return;h.preview=JSON.stringify(h.geometry());h.capture("snap-five-point-preview",19);return}
        if(h.step===19){h.doubleLock(v,730,700);h.step++;return}
        if(h.step===20){if(!h.check(!d.snapCalibration&&d.snapGrid.perspective.points.length===5&&JSON.stringify(h.geometry())===h.preview,"actual double click commits five unique points with exact preview geometry"))return;
            if(!h.check(a.selectedLayer(a.selectedBoard).content.length===0,"calibration never paints artwork"))return;
            w.requestClose();h.step++;return;}
    }}
}
