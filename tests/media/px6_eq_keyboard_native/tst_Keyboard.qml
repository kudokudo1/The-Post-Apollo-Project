import QtQuick
import QtTest
import "../../../widgets" as Deck
import "../../../widgets/MediaDeckPx6EqPreview.js" as Preview
import "../../../components"

Item {
    id: stage
    width:180; height:120
    property var presets: ({"recorder/high":0})
    property bool inspected:false
    property bool delayed:false
    property int pendingGain:0
    Deck.MediaDeckPx6BandDial {
        id:dial
        width:25; height:25
        x:10; y:10
        gain:Preview.setting(stage.presets,"recorder","high")
        requestedGain:stage.delayed?stage.pendingGain:gain
        live:stage.delayed
        inputAvailable:true
        accent:Colors.cyan
        label:"Recorder high EQ preset"
        onInspected: held=>stage.inspected=true
        onEdited: value=>{if(stage.delayed)stage.pendingGain=value;else stage.presets=Object.assign({},stage.presets,{"recorder/high":value});}
    }
    Deck.MediaDeckPx6EqReadout {
        id:readout
        x:55; y:10; width:62; height:78
        selection: Preview.describe(["recorder"],stage.presets,"recorder/high")
        live:stage.delayed
    }
    TestCase {
        name:"PX6EqKeyboard"
        when:windowShown
        function find(i,n) {
            if(i.objectName===n)return i;
            for(const c of i.children??[]) {const hit=find(c,n);if(hit)return hit;}
            return null;
        }
        function init(){
            stage.delayed=false;stage.pendingGain=0;stage.presets={"recorder/high":0};stage.inspected=false;
            readout.width=62;readout.height=78;
        }
        function test_actual_keyboard_request_and_angle() {
            dial.forceActiveFocus(Qt.TabFocusReason);
            verify(dial.activeFocus);
            keyClick(Qt.Key_Right);
            tryCompare(stage,"inspected",true);
            compare(stage.presets["recorder/high"],1);
            compare(find(readout,"mediaDeckPx6EqValue").text,"+1 dB");
            compare(find(readout,"mediaDeckPx6EqRotaryIndex").rotation,find(dial,"mediaDeckPx6BandDialIndexInk").rotation);
            keyClick(Qt.Key_Home);
            compare(stage.presets["recorder/high"],0);
            compare(find(readout,"mediaDeckPx6EqValue").text,"0 dB");
            compare(find(readout,"mediaDeckPx6EqRotaryIndex").rotation,0);
            compare(find(readout,"mediaDeckPx6EqTrack").text,"I");
            readout.width=24; readout.height=44; wait(100);
            verify(find(readout,"mediaDeckPx6EqPresetGraph").visible);
            const image=grabImage(readout);
            compare(image.width,24);compare(image.height,44);
        }
        function test_pending_detents_do_not_fake_readback(){
            stage.delayed=true;dial.forceActiveFocus(Qt.TabFocusReason);
            keyClick(Qt.Key_Right);keyClick(Qt.Key_Right);keyClick(Qt.Key_Right);
            compare(stage.pendingGain,3);
            compare(dial.gain,0);
            compare(find(readout,"mediaDeckPx6EqValue").text,"0 dB");
            compare(find(dial,"mediaDeckPx6BandDialIndexInk").rotation,0);
            stage.presets={"recorder/high":3};
            compare(dial.gain,3);
            compare(find(readout,"mediaDeckPx6EqValue").text,"+3 dB");
            compare(find(readout,"mediaDeckPx6EqRotaryIndex").rotation,find(dial,"mediaDeckPx6BandDialIndexInk").rotation);
        }
    }
}
