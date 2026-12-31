import QtQuick
import "FavoritesFacePolicy.js" as Face
Item {
    id:root
    property bool active:false
    property bool autoStart:true
    property bool clickPulse:false
    property bool blinking:false
    property bool doubleBlinkPending:false
    function schedule(){if(active){blink.interval=Face.BLINK_MIN+Math.floor(Math.random()*Face.BLINK_RANGE);blink.restart()}}
    function pulse(){if(active){clickPulse=true;pulseTimer.restart()}}
    function reset(){blink.stop();end.stop();gap.stop();secondEnd.stop();pulseTimer.stop();clickPulse=false;blinking=false;doubleBlinkPending=false}
    onActiveChanged:if(autoStart){reset();if(active)schedule()}
    Component.onCompleted:if(autoStart&&active)schedule()
    Timer{id:blink;repeat:false;onTriggered:{root.doubleBlinkPending=Math.random()<Face.DOUBLE_CHANCE;root.blinking=true;end.restart()}}
    Timer{id:end;interval:Face.BLINK_MS;repeat:false;onTriggered:{root.blinking=false;if(root.doubleBlinkPending){root.doubleBlinkPending=false;gap.restart()}else root.schedule()}}
    Timer{id:gap;interval:Face.GAP_MS;repeat:false;onTriggered:{root.blinking=true;secondEnd.restart()}}
    Timer{id:secondEnd;interval:Face.BLINK_MS;repeat:false;onTriggered:{root.blinking=false;root.schedule()}}
    Timer{id:pulseTimer;interval:Face.PULSE_MS;repeat:false;onTriggered:root.clickPulse=false}
}
