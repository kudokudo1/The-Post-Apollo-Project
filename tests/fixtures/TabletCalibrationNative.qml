import QtQuick
import QtTest
import Quickshell
import "widgets/cpuplus"
ShellRoot{
    id:fixture
    property int step:0
    property var saved:null
    property bool canceled:false
    TestEvent{id:pointer}
    PanelWindow{
        id:window;screen:Quickshell.screens[0];anchors{left:true;right:true;top:true;bottom:true}
        color:"transparent"
        TabletCalibrationSurface{id:surface;anchors.fill:parent;baselineMatrix:[1,0,0,0,1,0];targetOutput:window.screen.name;onAcceptRequested:m=>fixture.saved=m;onCancelRequested:fixture.canceled=true}
    }
    function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children??[]){const r=find(c,n);if(r)return r;}return null;}
    function check(ok,why){if(!ok){console.error("TABLET_CALIBRATION_FAIL",why);Qt.exit(1);}return ok;}
    Timer{interval:350;repeat:true;running:true;onTriggered:{
        if(!surface.width||!surface.height)return;
        const a={type:PointerDevice.Stylus,systemId:42},other={type:PointerDevice.Stylus,systemId:43};
        if(fixture.step===0){
            pointer.mouseClick(surface,surface.width*.1,surface.height*.1,Qt.LeftButton,Qt.NoModifier,0);
            if(!fixture.check(surface.samples.length===0,"mouse must not capture tablet point"))return;
            const t=surface.points;
            for(let i=0;i<4;i++){
                const p=t[i];
                if(i===1&&!fixture.check(!surface.capture(other,p.x*surface.width,p.y*surface.height),"different pen refused"))return;
                if(!fixture.check(surface.capture(a,(p.x*.8+.1)*surface.width,(p.y*.9+.03)*surface.height),"synthetic actual capture admission"))return;
            }
            if(!fixture.check(surface.complete&&Math.abs(surface.result[0]-1.25)<.0001&&Math.abs(surface.result[4]-1/.9)<.0001,"actual four-corner solver"))return;
            fixture.step++;return;
        }
        if(fixture.step===1){
            const button=fixture.find(surface,"tabletCalibrationReview");
            if(!fixture.check(pointer.mouseClick(button,button.width/2,button.height/2,Qt.LeftButton,Qt.NoModifier,0)&&fixture.saved?.length===6,"actual Review pointer yields draft, no host write"))return;
            fixture.step++;return;
        }
        if(fixture.step===2){
            surface.invalidate();if(!fixture.check(!surface.complete,"stale output clears candidate"))return;
            const button=fixture.find(surface,"tabletCalibrationCancel");
            if(!fixture.check(pointer.mouseClick(button,button.width/2,button.height/2,Qt.LeftButton,Qt.NoModifier,0)&&fixture.canceled,"actual cancel"))return;
            console.info("TABLET_CALIBRATION_NATIVE_PASS");Qt.quit();
        }
    }}
}
