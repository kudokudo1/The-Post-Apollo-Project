import QtQuick
import QtTest
import Quickshell
import "widgets"
import "services/tesseract" as Spatial

ShellRoot {
    id: h
    property int phase: 0
    TestEvent { id: pointer }
    TestCase { id: keys; when: false }
    Spatial.WidgetGeometryStore { id: store }
    Loader {
        id: shelfLoader
        active: true
        sourceComponent: CredenzaW { screen:Quickshell.screens[0]; menuOpen:true; geometryStore:store }
    }
    readonly property var shelf: shelfLoader.item
    property var savedPosition:null
    property string outputName:""
    property int ticks:0
    property int layoutWait:0
    property int dragAttempts:0
    function find(item, name) {
        if (!item) return null;
        if (item.objectName === name) return item;
        for (const child of (item.children || [])) {
            const found = find(child, name);
            if (found) return found;
        }
        return null;
    }
    function check(ok, label) {
        if (!ok) { console.error("SHELF_TESS_FAIL",phase,label,shelf?.sizeTick,shelf?.width,shelf?.height); Qt.callLater(() => Qt.exit(1)); }
        return ok;
    }
    // Independent measured old anchors. Clamp before interpolating, as
    // the old curve did on a small screen. No reliance on the new stops.
    function expected(width,height){
        const maxW=Math.max(1,width-30),maxH=Math.max(1,height-165);
        const lerp=(a,b,m)=>Math.round(Math.min(a,m)+(Math.min(b,m)-Math.min(a,m))*18/33);
        const w=Math.min(1000,maxW),q=Math.min(720,maxH);
        return [{width:lerp(560,780,maxW),height:lerp(460,590,maxH)},
                {width:w,height:q},{width:Math.round((w+maxW)/2),height:Math.round((q+maxH)/2)},
                {width:maxW,height:maxH}];
    }
    function fits(size){return shelf.width===size.width&&shelf.height===size.height
        && shelf.placementOwner.footprint.width===size.width&&shelf.placementOwner.footprint.height===size.height;}
    function dragTick(slider, goal) {
        const thumb = h.find(slider, "selectorHardwareThumb");
        if (!h.check(thumb && thumb.width && slider.handleTravel() > 0, "painted slider thumb")) return;
        const p = thumb.mapToItem(slider, thumb.width / 2, thumb.height / 2);
        const dest = p.y + slider.handleYForValue(goal) - slider.handleYForValue(slider.currentValue);
        keys.mousePress(slider, p.x, p.y);
        keys.mouseMove(slider, p.x, dest, 20, Qt.LeftButton);
        keys.mouseRelease(slider, p.x, dest);
    }
    Timer {
        interval: 260; running:true; repeat:true
        onTriggered: {
            if (++h.ticks > 100) { h.check(false, "timed out"); return; }
            if(!h.shelf?.screen||!h.shelf.placementOwner.ready)return;
            const shelf=h.shelf, placement=shelf.placementOwner;
            const sizes=h.expected(shelf.screen.width,shelf.screen.height);
            const frame = h.find(shelf.contentItem, "shelfPanel");
            const chrome = frame ? h.find(frame, "managedWidgetChrome") : null;
            const cube = chrome ? h.find(chrome, "managedHeaderCube") : null;
            if (!cube || !cube.visible || !cube.width) return;
            if(h.phase===0){
                if(!h.check(shelf.sizeTick===0&&h.fits(sizes[0])&&shelf.margins.right===15&&shelf.margins.bottom===73,"compact old 18% geometry/default anchor"))return;
                if(shelf.screen.width>=810&&shelf.screen.height>=755&&!h.check(shelf.width===680&&shelf.height===531,"actual 680x531 compact"))return;
                if(!h.check(shelf.sizeStops.map(s=>s.tick).join(",")==="0,33,67,100"&&shelf.sizeStops.map(s=>s.label).join(",")==="COMPACT,MEDIUM,EXPANDED,FULL","same preset names/ticks"))return;
                if(!h.check(placement.storedLevel==="compact","logical compact saved level"))return;
                if(!h.check(pointer.mouseClick(cube,cube.width/2,cube.height/2,Qt.MiddleButton,Qt.NoModifier,0),"actual cube opens size"))return;
                h.phase=1;return;
            }
            if(h.phase===1){
                const slider=h.find(chrome,"tesseractSizeSlider");
                if(!h.check(frame.managedManagementOpen&&slider&&slider.maximumValue===100&&slider.enabledSlider,"actual shared slider"))return;
                if(!h.check(chrome.stepSize(1),"advance first actual stop"))return;
                h.phase=2;return;
            }
            if(h.phase===2){
                if(!h.fits(sizes[1])&&++h.layoutWait<10)return;
                if(!h.check(shelf.sizeTick===33&&h.fits(sizes[1])&&placement.storedLevel==="medium","medium old 67% actual footprint"))return;
                if(shelf.screen.width>=1030&&shelf.screen.height>=885&&!h.check(shelf.width===1000&&shelf.height===720,"actual 1000x720 medium"))return;
                if(!h.check(placement.locks(false,true)&&!shelf.requestSizeTick(67)&&shelf.sizeTick===33,"dimension lock actual refusal"))return;
                if(!h.check(placement.locks(false,false),"dimension unlock"))return;
                h.layoutWait=0; h.phase=3;return;
            }
            if(h.phase===3){
                const slider=h.find(chrome,"tesseractSizeSlider");
                if(!slider?.enabledSlider)return;
                h.dragTick(slider,48);h.phase=4;return;
            }
            if(h.phase===4){
                if(shelf.sizeTick===33&&++h.dragAttempts<4){h.phase=3;return;}
                if(shelf.width!==shelf.shelfGeometry.width&&++h.layoutWait<10)return;
                const f=(shelf.sizeTick-33)/34;
                if(!h.check(shelf.sizeTick>=46&&shelf.sizeTick<=50
                    &&h.fits({width:Math.round(sizes[1].width+(sizes[2].width-sizes[1].width)*f),
                              height:Math.round(sizes[1].height+(sizes[2].height-sizes[1].height)*f)})
                    &&placement.storedLevel===""&&shelf.margins.right===15&&shelf.margins.bottom===73,
                    "actual off-notch interpolation/session-only level"))return;
                console.info("SHELF_TESS_DRAG",shelf.sizeTick,shelf.width,shelf.height);
                chrome.stepSize(1);h.layoutWait=0;h.phase=5;return;
            }
            if(h.phase===5){
                if(!h.fits(sizes[2])&&++h.layoutWait<10)return;
                if(!h.check(shelf.sizeTick===67&&h.fits(sizes[2])&&placement.storedLevel==="expanded","expanded midpoint actual native"))return;
                chrome.stepSize(1);h.layoutWait=0;h.phase=6;return;
            }
            if(h.phase===6){
                if(!h.fits(sizes[3])&&++h.layoutWait<10)return;
                if(!h.check(shelf.sizeTick===100&&h.fits(sizes[3])&&!shelf.requestSizeTick(1000)&&placement.storedLevel==="full","unchanged full safe viewport and invalid tick"))return;
                console.info("SHELF_TESS_SNAP",JSON.stringify({output:[shelf.screen.width,shelf.screen.height],stops:sizes}));
                if(!h.check(shelf.requestSizeTick(33),"return to medium for exact saved pose"))return;
                h.layoutWait=0;h.phase=7;return;
            }
            if(h.phase===7){
                if(!h.fits(sizes[1])&&++h.layoutWait<10)return;
                if(!h.check(placement.request(shelf.screen.name,shelf.screen.width-100,shelf.screen.height-100),"actual owner clamps requested pose"))return;
                h.savedPosition=placement.requestedPosition;h.outputName=shelf.screen.name;
                if(!h.check(placement.locks(true,true)&&placement.save(false),"existing explicit geometry owner save"))return;
                h.phase=8;return;
            }
            if(h.phase===8){
                if(store.storageState==="saving")return;
                const saved=store.recordForOutput("shelf",h.outputName);
                if(!h.check(saved?.level==="medium"&&saved.position?.x===h.savedPosition.x&&saved.position?.y===h.savedPosition.y&&saved.positionLocked&&saved.dimensionLocked,"actual acknowledged level and pose saved"))return;
                shelfLoader.active=false;
                Qt.callLater(()=>{shelfLoader.active=true;h.phase=9;});return;
            }
            if(h.phase===9){
                if(!placement.ready)return;
                if(!h.check(shelf.sizeTick===33&&h.fits(sizes[1])&&placement.storedLevel==="medium"&&placement.positionLocked&&placement.dimensionLocked
                    &&placement.requestedPosition?.x===h.savedPosition.x&&placement.requestedPosition?.y===h.savedPosition.y
                    &&shelf.margins.right===shelf.screen.width-shelf.width-placement.left
                    &&shelf.margins.bottom===shelf.screen.height-shelf.height-placement.top,"actual remount restored new medium and saved lock/pose"))return;
                console.info("SHELF_TESS_RESTORE_PASS",shelf.screen.width,shelf.screen.height);
                Qt.callLater(()=>Qt.exit(0));return;
            }
        }
    }
}
