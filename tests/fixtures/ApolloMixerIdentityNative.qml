import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "modules"
import "widgets"

ShellRoot {
    id:fixture
    property int phase:0
    property int ticks:0
    property bool waiting:false
    readonly property string expected:"Malik’s Song // Apollo Mixer"
    TestEvent{id:pointer}
    PanelWindow {
        screen:Quickshell.screens[0]
        anchors{top:true;left:true}
        implicitWidth:220;implicitHeight:70;color:"transparent"
        Volumebar{id:dock;mixerOutput:Quickshell.screens[0];width:implicitWidth;height:implicitHeight}
    }
    function find(item,name){if(!item)return null;if(item.objectName===name)return item;for(const c of item.children||[]){const r=find(c,name);if(r)return r;}return null;}
    function check(ok,message){if(!ok){console.error("APOLLO_MIXER_IDENTITY_FAIL",message);Qt.callLater(()=>Qt.exit(1));}return ok;}
    function click(item){return item&&item.visible&&pointer.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,0);}
    Timer {
        interval:250;repeat:true;running:true
        onTriggered:{
            if(++fixture.ticks>80){fixture.check(false,"timeout "+fixture.phase);return;}
            if(fixture.waiting)return;
            if(fixture.phase===0){
                if(!fixture.check(!dock.mixerWindow&&dock.Accessible.name==="Volume and "+fixture.expected&&dock.Accessible.description.includes(fixture.expected),"actual unchanged launcher exposes exact identity"))return;
                if(fixture.check(fixture.click(dock),"real volume launcher pointer"))fixture.phase++;return;
            }
            const owner=dock.mixerWindow;
            if(!owner)return;
            const frame=fixture.find(owner.contentItem,"apolloMixerFrame");
            const heading=fixture.find(frame,"managedDefaultHeading");
            if(fixture.phase===1){
                if(!frame||!heading||!owner.menuOpen)return;
                if(!fixture.check(owner.objectName==="apolloMixerWindow"&&dock.open&&owner.displayName===fixture.expected&&frame.widgetName===fixture.expected&&frame.widgetHeading===fixture.expected&&heading.text===fixture.expected&&heading.visible&&owner.sizeTick===0&&frame.width===1000&&heading.width>=heading.implicitWidth&&heading.contentWidth<=heading.width+.1,"exact visible compact title and stable actual owner"))return;
                if(!fixture.check(["managedHeaderSoul","managedHeaderPrism","managedHeaderCube","managedHeaderClose"].every(n=>fixture.find(frame,n)?.visible),"original header controls remain visible"))return;
                fixture.waiting=true;heading.grabToImage(img=>{if(!fixture.check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/mixer-heading.png"),"actual header pixels"))return;fixture.waiting=false;fixture.phase++;});return;
            }
            if(fixture.phase===2){if(fixture.check(fixture.click(fixture.find(frame,"managedHeaderClose")),"actual same close control"))fixture.phase++;return;}
            if(fixture.phase===3){
                if(!fixture.check(!owner.menuOpen&&!dock.open&&dock.mixerWindow===owner,"closed same window no changed ownership"))return;
                if(fixture.click(dock))fixture.phase++;return;
            }
            if(fixture.phase===4){
                if(!fixture.check(owner.menuOpen&&dock.open&&dock.mixerWindow===owner&&heading.text===fixture.expected,"actual reopen preserves exact identity and owner"))return;
                console.info("APOLLO_MIXER_IDENTITY_NATIVE_PASS launcher=1 compact=1 full_title=1 controls=1 close=1 reopen=1");Qt.quit();
            }
        }
    }
}
