import QtQuick
import "../components"
import "SoulAdjustmentPolicy.js" as Adjustment

// On-device CMYK ink density, not editable document channels. One explicit
// apply replaces only the chosen correction; saved proof remains independent.
Column {
    id:root
    required property var session
    property string channel:"C"
    property bool expanded:false
    readonly property var channels:["C","M","Y","K"]
    readonly property var tone:session.result?.tone??null
    readonly property string toneKey:JSON.stringify(tone)
    visible:session.result?.space==="CMYK"
    height:visible?implicitHeight:0
    spacing:3
    function reload(){fields.load(tone?.[channel]??Adjustment.defaultsFor("levels"))}
    function apply(){if(!fields.valid)return false;const next=Object.assign({},tone??{});next[channel]=fields.value;return session.changeTone(next)}
    function removeChannel(){const next=Object.assign({},tone??{});delete next[channel];return session.changeTone(Object.keys(next).length?next:null)}
    onToneKeyChanged:reload()
    onChannelChanged:reload()
    SoulSettingsModeButton{objectName:"soulProofToneOpen";width:parent.width;height:26;textOnly:true;labelText:"TONAL CORRECTION"+(root.tone?" // ON":"");selected:root.expanded;enabled:!root.session.busy;onTriggered:{root.expanded=!root.expanded;if(root.expanded)root.reload()}}
    Column{
        width:parent.width;height:visible?implicitHeight:0;visible:root.expanded;spacing:3
        SoulMenuHashText{width:parent.width;wrapMode:Text.Wrap;color:Colors.white;font.pixelSize:9;text:"Output ink density only. 0 = no ink, 255 = full ink. Saved correction also applies to explicit CMYK output conversion."}
        Row{
            width:parent.width;height:26;spacing:3
            Repeater{model:root.channels;SoulSettingsModeButton{
                required property string modelData
                objectName:"soulProofToneChannel_"+modelData;width:(parent.width-9)/4;height:26;textOnly:true;labelText:modelData+(root.tone?.[modelData]?"*":"")
                selected:root.channel===modelData;enabled:!root.session.busy;onTriggered:root.channel=modelData
            }}
        }
        SoulAdjustmentFields{id:fields;width:parent.width;inputPrefix:"soulProofTone";modes:["levels","curves"];channelDescription:root.channel+" ink";editable:!root.session.busy}
        SoulSettingsModeButton{objectName:"soulProofToneApply";width:parent.width;height:26;textOnly:true;labelText:"APPLY "+root.channel+" CORRECTION";enabled:!root.session.busy&&fields.valid;onTriggered:root.apply()}
        SoulSettingsModeButton{resetArtwork:true;objectName:"soulProofToneResetChannel";width:parent.width;height:26;textOnly:true;labelText:"RESET "+root.channel;enabled:!root.session.busy&&!!root.tone?.[root.channel];onTriggered:root.removeChannel()}
        SoulSettingsModeButton{objectName:"soulProofToneOff";width:parent.width;height:26;textOnly:true;labelText:"TONAL CORRECTION OFF";enabled:!root.session.busy&&!!root.tone;onTriggered:root.session.changeTone(null)}
    }
}
