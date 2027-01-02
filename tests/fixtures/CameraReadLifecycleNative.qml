import QtQuick
import QtTest
import Quickshell
import "widgets"

ShellRoot {
    id:h
    property int stage:0
    property int ticks:0
    property var receipt:null
    property int galleryRequests:0
    QtObject {
        id:transport
        function submit(action,args,done) {
            if(action==="status") {done({ok:true,videoDevices:[],recording:{recording:false}});return;}
            if(action==="gallery") {h.galleryRequests++;h.receipt=done;return;}
            h.check(false,"unexpected action "+action);
        }
    }
    CameraW { id:camera; screen:Quickshell.screens[0]; menuOpen:true; cameraTestTransport:transport; TestEvent{id:pointer} }
    function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const c of i.children??[]){const r=find(c,n);if(r)return r;}return null}
    function get(n){return find(camera.contentItem,n)}
    function click(i){return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    function check(ok,msg){if(!ok){console.error("CAMERA_READ_LIFECYCLE_FAIL",stage,msg);Qt.exit(1)}return ok}
    function finish(payload){const callback=receipt;receipt=null;callback(payload)}
    Timer{interval:180;running:true;repeat:true;onTriggered:{
        if(++h.ticks>100){h.check(false,"timeout");return}
        if(h.stage===0){const mode=get("cameraMode_gallery");if(!mode||camera.busy)return;
            if(!h.check(h.click(mode)&&camera.readLifecycle("gallery").phase==="running"&&h.galleryRequests===1,"gallery actual request"))return;
            h.stage++;return}
        const b=get("cameraGalleryRefresh");
        if(h.stage===1){if(!b||!h.receipt)return;if(!h.check(b.repeatLifecycle.phase==="running"&&!b.available&&!camera.loadGallery(false),"inflight no duplicate"))return;h.finish({ok:true,files:[],page:0,total:0});h.stage++;return}
        if(h.stage===2){if(!b)return;if(!h.check(b.repeatLifecycle.phase==="success"&&b.available&&h.click(b)&&h.galleryRequests===2,"read completed then actual refresh"))return;h.finish({ok:false,error:"SYNTHETIC_REFUSAL"});h.stage++;return}
        if(h.stage===3){if(!b)return;if(!h.check(b.repeatLifecycle.phase==="failure"&&b.available&&h.click(b)&&h.galleryRequests===3,"failed receipt then retry"))return;h.stage++;return}
        if(h.stage===4){if(!b)return;if(!h.check(b.repeatLifecycle.phase==="running"&&!!h.receipt,"retry running"))return;
            camera.menuOpen=false;h.finish({ok:true,files:[],page:0,total:0});h.stage++;return}
        if(h.stage===5){if(!h.check(!camera.menuOpen&&camera.readLifecycle("gallery").phase==="success"&&!camera.busy&&h.galleryRequests===3,"hidden completion no extra request"))return;
            console.info("CAMERA_READ_LIFECYCLE_PASS");Qt.quit();}
    }}
}
