import QtQuick
import QtTest
import Quickshell
import "widgets"
import "services/tesseract" as Spatial
ShellRoot {
    id:h
    property int phase:0
    property int ticks:0
    property int routeCount:0
    property int unrelatedCount:0
    property int previewStarts:0
    Spatial.WidgetGeometryStore{id:store}
    QtObject {
        id:bindings
        property var output:Quickshell.screens[0]
        property var geometryStore:store
        property var registry:null
        property string earlyMode:""
        property var telemetry:null
        property var nameplates:null
        property var fan:null
        property bool relationshipActive:false
        property bool relationshipSelected:false
        property bool captureActive:false
        function openCamera(){h.routeCount++;return camera.openWebcamFromNavigation();}
        function opening(a,b,c,d){}
        function killWork(a,b,c,d){}
        function work(a,b,c,d){}
    }
    AppControlShellMount{id:app;shellBindings:bindings;menuOpen:true}
    CameraW{id:camera;screen:Quickshell.screens[0];geometryStore:store;dockCenterX:640;previewTestTransport:({start:()=>h.previewStarts++,stop:()=>{}})}
    TestEvent{id:pointer}
    function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const c of i.children??[]){const a=find(c,n);if(a)return a;}return null;}
    function check(ok,why){if(!ok){step.stop();console.error("CAMERA_ROUTE_FAIL",phase,why);Qt.exit(1);}return ok;}
    Timer{id:step;interval:300;repeat:true;running:true;onTriggered:{
        if(++h.ticks>100){h.check(false,"timeout");return;}
        if(h.phase===0){
            const search=h.find(app.contentItem,"appControlSearchInput");if(!search)return;
            search.text="PA Camera Fixture";h.phase++;return;
        }
        if(h.phase===1){
            const row=app.selectedResult();
            if(!row||String(row.id||"").toLowerCase().replace(/\\.desktop$/,"")!=="org.gnome.snapshot"){
                if(app.resultCount()>0)app.selectedResultIndex=0;return;
            }
            if(!h.check(app.appEntryIsFlatpak(row),"actual desktop entry class is Flatpak"))return;
            const launch=h.find(app.contentItem,"appControlLaunchAction");if(!launch||!launch.available)return;
            if(!h.check(pointer.mouseClick(launch,launch.width/2,launch.height/2,Qt.LeftButton,Qt.NoModifier,0),"actual Camera Launch click"))return;
            h.phase++;return;
        }
        if(h.phase===2){
            const pane=h.find(camera.contentItem,"cameraWebcamPane");
            if(!pane||camera.busy)return;
            if(!h.check(h.routeCount===1&&camera.menuOpen&&camera.activeView==="webcam"&&!camera.recording&&!pane.helperRunning&&!pane.intent&&h.previewStarts===0&&!app.menuOpen,"real Webcam mode selected with no recording, preview or countdown"))return;
            camera.menuOpen=false;app.menuOpen=true;
            app.launchApplication({id:"unrelated.camera",name:"Camera",command:"fixture",execute:()=>h.unrelatedCount++});
            if(!h.check(h.routeCount===1&&h.unrelatedCount===1&&!camera.menuOpen,"other Camera label retains ordinary launcher"))return;
            app.menuOpen=true;
            app.launchApplication({id:"org.gnome.Snapshot.desktop",name:"Camera",command:"fixture",execute:()=>h.unrelatedCount++});
            if(!h.check(h.routeCount===2&&h.unrelatedCount===1&&camera.menuOpen&&camera.activeView==="webcam","exact desktop suffix and no external execute"))return;
            step.stop();console.info("APP_CONTROL_CAMERA_ROUTE_PASS");Qt.quit();
        }
    }}
}
