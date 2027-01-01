import QtQuick
import Quickshell
import Quickshell.Io
import "widgets"
import "widgets/messanger"
ShellRoot {
    id:h
    property int phase:0
    property int ticks:0
    property var startRect:null
    property var finalRect:null
    property point looseStart:Qt.point(-1,-1)
    property int dx:-88
    property int dy:36
    property int requestedWidth:0
    property int requestedHeight:0
    property bool resizeFinished:false
    MessagingW{id:social;screen:Quickshell.screens[0]}
    MediaDeckWidgetPatchBay {
        id:ports
        widgetId:"social";bottomLeftOutput:true;usbCEnabled:true
        launcherScreen:social.screen
        sourceScreen:social.audioPatchScreen??social.screen
        hostVisible:social.menuOpen;face:social.audioPatchFace
    }
    // An independently parked module is not a mounted Social receptacle.
    MediaDeckWidgetPatchBay {
        id:loose
        widgetId:"loose-fixture";detachedMicrophone:true
        detachedA:Qt.point(100,180);sourceScreen:social.screen
        hostVisible:true;face:social.audioPatchFace
    }
    Process {
        id:resize
        command:["swaymsg","[con_id="+String(social.socialPatchBacking?.conId??0)+"] resize set width "
            +h.requestedWidth+" px height "+h.requestedHeight+" px"]
        onExited:(code,status)=>{ if(code!==0||status!==0)h.fail("private exact resize command");else h.resizeFinished=true }
    }
    Component.onCompleted:social.menuOpen=true
    function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children||[]){const a=find(c,n);if(a)return a;}return null;}
    function fail(why){console.error("SOCIAL_NATIVE_TITLE_FAIL",phase,why);Qt.callLater(()=>Qt.exit(1));return false}
    function check(ok,why){return ok||fail(why)}
    function near(a,b,t=1){return Math.abs(a-b)<=t}
    function same(a,b){return near(a.x,b.x)&&near(a.y,b.y)&&near(a.width,b.width)&&near(a.height,b.height)}
    function pointSame(a,b){return near(a.x,b.x,.2)&&near(a.y,b.y,.2)}
    function exactFace(){
        const r=social.socialPatchBacking;return r?Qt.rect(r.x-social.nativeSocialSurface.contentItem.Screen.virtualX,
            r.y-social.nativeSocialSurface.contentItem.Screen.virtualY,r.width,r.height):Qt.rect(0,0,0,0)
    }
    function verifyPorts(expectUsb){
        const face=social.audioPatchFace, mic=h.find(ports.contentItem,"socialPatchMicInCollar"),
            out=h.find(ports.contentItem,"socialPatchOutCollar"),usb=h.find(ports.contentItem,"socialPatchUsbCSocket"),
            head=h.find(ports.contentItem,"socialPatchMicGrip");
        if(!check(face.width>0&&same(face,exactFace())&&same(ports.chassis,face),"mounted face is actual observed backing"))return false;
        if(!check(ports.shown&&mic?.visible&&out?.visible&&head?.visible&&head.attached,"actual collars and seated stock microphone visible"))return false;
        if(!check(near(mic.y+mic.height/2,ports.micY,.2)&&near(mic.x,ports.side>0?ports.wall-1:ports.wall+1-mic.width,.2),"collar sits on exact backing wall"))return false;
        if(!check(pointSame(head.tip,head.contact(head.homeRow)),"seated head follows actual collar"))return false;
        if(!check(!!usb&&ports.usbCPatchPort.visible===ports.usbCVisible&&usb.visible===ports.usbCVisible,"USB publication and paint agree"))return false;
        if(expectUsb&&!check(usb.visible&&ports.usbCPatchPort.point.x>=0&&ports.usbCPatchPort.point.y>=0,"visible USB after physical resize"))return false;
        const park=h.find(loose.contentItem,"loose-fixturePatchMicGrip");
        if(!check(park?.visible&&pointSame(park.tip,looseStart),"deliberately detached module remains parked"))return false;
        return true;
    }
    Timer {
        interval:200;repeat:true;running:true
        onTriggered:{
            if(++h.ticks>300){h.fail("timeout "+JSON.stringify({ready:social.socialReady,backing:social.socialPatchBacking,face:social.audioPatchFace,menu:social.menuOpen}));return}
            const window=social.nativeSocialSurface,grip=h.find(window.contentItem,"socialPositionDrag");
            if(h.phase===0){
                const park=h.find(loose.contentItem,"loose-fixturePatchMicGrip");
                if(!social.menuOpen||!social.socialReady||!social.socialPatchBacking||!ports.shown||!park?.visible||!grip?.visible||!grip.enabled||grip.width<32)return;
                h.looseStart=park.tip;
                if(!h.verifyPorts(false))return;
                const actual=social.audioPatchFace,x=social.sharedPanelX,y=social.sharedPanelY;
                social.sharedPanelX=x+45;social.sharedPanelY=y+20;
                const unchanged=h.same(actual,social.audioPatchFace)&&h.same(actual,ports.chassis);
                social.sharedPanelX=x;social.sharedPanelY=y;
                if(!h.check(unchanged,"uncommitted shared/guest lead must not move attached ports"))return;
                h.startRect=social.socialPatchBacking;
                const p=grip.mapToItem(window.contentItem,grip.width/2,grip.height/2);
                const px=Math.round(h.startRect.x+p.x),py=Math.round(h.startRect.y+p.y);
                if(px+h.dx<0)h.dx=88;if(py+h.dy>=1079)h.dy=-36;
                console.info("SOCIAL_TITLE_POINTER_READY",JSON.stringify({x:px,y:py,endX:px+h.dx,endY:py+h.dy}));
                h.phase++;h.ticks=0;return;
            }
            if(h.phase===1){
                const a=h.startRect,b=social.socialPatchBacking;
                if(!b||Math.abs(b.x-(a.x+h.dx))>2||Math.abs(b.y-(a.y+h.dy))>2)return;
                if(!h.verifyPorts(false))return;
                h.requestedWidth=Math.max(500,Math.round(b.width-140));h.requestedHeight=Math.max(400,Math.round(b.height-120));
                resize.running=true;h.phase++;h.ticks=0;return;
            }
            if(h.phase===2){
                const b=social.socialPatchBacking;
                if(!h.resizeFinished||!b||!h.near(b.width,h.requestedWidth,2)||!h.near(b.height,h.requestedHeight,2))return;
                if(!h.verifyPorts(true))return;
                h.finalRect=b;
                social.menuOpen=false;h.phase++;h.ticks=0;return;
            }
            if(h.phase===3){
                if(social.menuOpen||social.nativeSocialSurface.visible)return;
                if(!h.check(social.socialPatchBacking===null&&social.audioPatchFace.width===0&&!ports.shown&&!ports.usbCVisible&&!ports.visible,"closed attached bay retires, no stale port face"))return;
                const park=h.find(loose.contentItem,"loose-fixturePatchMicGrip");
                if(!h.check(park?.visible&&h.pointSame(park.tip,h.looseStart),"closed Social does not move detached module"))return;
                social.menuOpen=true;h.phase++;h.ticks=0;return;
            }
            if(h.phase===4){
                const backing=social.socialPatchBacking;
                if(!social.socialReady||!backing||!ports.shown)return;
                if(!h.check(h.same(backing,h.finalRect),"reopen uses fresh observed saved backing")||!h.verifyPorts(true))return;
                console.info("SOCIAL_PATCH_PORTS_RESULT",JSON.stringify({before:h.startRect,after:backing,face:social.audioPatchFace,detached:h.looseStart}));
                console.info("SOCIAL_PATCH_PORTS_PASS attached collars, stock head, USB, real move+resize, close/reopen, detached pose");
                console.info("SOCIAL_NATIVE_TITLE_PASS");h.phase++;h.ticks=0;return;
            }
            if(h.phase===5&&h.ticks>15)Qt.quit();
        }
    }
}
