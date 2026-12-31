import QtQuick
import QtQuick.Controls as Controls

// Presentation only: a stored-data deletion affordance, never a window
// close, popup dismissal, or direct writer. Caller retains its exact guard.
ActionButton {
    id: burn
    documentSelectionRole: "exclude"
    implicitWidth: 29
    implicitHeight: 27
    width: implicitWidth
    height: width * 16 / 17
    destructive: true
    accentColor: Colors.red
    acceptedButtons: legacyOwnerConfirmation ? Qt.LeftButton : Qt.LeftButton | Qt.RightButton
    property bool useStandardActionFace: false
    redActionFace: !useStandardActionFace && !normalFace && Qt.colorEqual(accentColor, Colors.red)
    // Ordinary Burn uses two deliberate activations on the same exact
    // target. This is local presentation/intent only: the caller still
    // owns selection, authorization, validation, execution and receipts.
    // Explicit legacy binding is only for existing owner-managed flows
    // until they are migrated, not a default one-click permission.
    property bool legacyOwnerConfirmation: false
    property string burnTargetKey: ""
    property bool reducedMotion: false
    property var receiptVisualLayer:null
    // Protected/ambiguous owner flows can explicitly refuse immediate Burn.
    property bool immediateBurnAllowed: true
    readonly property string burnState: lifecycle.state
    readonly property string burnNotice: lifecycle.notice
    readonly property bool burnArmedState: burnState === "armed"
    readonly property bool burnWorking: burnState === "working"
    readonly property bool burnTerminal: burnState === "success" || burnState === "failure"
    readonly property int successPresentationMs: ash.presentationDurationMs
    property real armLight:burnArmedState?1:0
    Behavior on armLight {
        enabled:!burn.reducedMotion
        NumberAnimation{duration:burn.burnArmedState?720:240;easing.type:Easing.InOutCubic}
    }
    signal burnArmed(string key)
    signal burnCommitRequested(string key, string token)
    QtObject {
        id:lifecycle
        property string state:"idle"
        property string key:""
        property string token:""
        property string notice:""
        property double armedAt:0
        property double lastImmediateAt:0
        property string lastImmediateKey:""
        property int serial:0
    }
    selected: !legacyOwnerConfirmation && burnArmedState
    contentGlowSelectedOpacity: legacyOwnerConfirmation?1:contentGlowHoverOpacity+(1-contentGlowHoverOpacity)*armLight
    softGlowSelectedOpacity: legacyOwnerConfirmation?.86:softGlowHoverOpacity+(.86-softGlowHoverOpacity)*armLight
    selectedSoftGlowColor: Colors.red
    selectedBorderColor: Colors.red
    selectedFillColor: Colors.black
    keyboardActivationSignal:"leftClicked"

    function armResolvedTarget(key){
        if(legacyOwnerConfirmation||!visible||!available||!interactive||burnWorking||key.length===0||key!==burnTargetKey)return false;
        resultTimer.stop();lifecycle.key=key;lifecycle.token="";lifecycle.armedAt=Date.now();
        lifecycle.notice="BURN ARMED // CLICK AGAIN";lifecycle.state="armed";armTimer.restart();burnArmed(key);return true;
    }
    function cancelBurn(){
        if(burnWorking)return false;
        armTimer.stop();resultTimer.stop();lifecycle.key="";lifecycle.token="";lifecycle.notice="";lifecycle.state="idle";return true;
    }
    function activateBurn(immediate=false){
        if(legacyOwnerConfirmation||!visible||!available||!interactive||burnWorking||burnTargetKey.length===0)return false;
        const exactKey=burnTargetKey;
        // Success is a presentation, not an owner-wide cooldown. Still
        // refuse the same completed receipt during its success animation.
        if(burnState==="success"&&lifecycle.key===exactKey)return false;
        if(immediate&&(!immediateBurnAllowed||(lifecycle.lastImmediateKey===exactKey&&Date.now()-lifecycle.lastImmediateAt<250)))return false;
        if(!burnArmedState){
            if(!armResolvedTarget(exactKey))return false;
            if(!immediate)return true;
        }
        // The synchronous owner preflight captures the exact target even for
        // right-click. If that preflight changes eligibility/identity, refuse.
        if(!burnArmedState||!visible||!available||!interactive||lifecycle.key!==exactKey||burnTargetKey!==exactKey||(immediate&&!immediateBurnAllowed)){cancelBurn();return false;}
        // Left remains two deliberate clicks; right is one deliberate action.
        if(!immediate&&Date.now()-lifecycle.armedAt<250)return false;
        if(immediate){lifecycle.lastImmediateAt=Date.now();lifecycle.lastImmediateKey=exactKey;}
        armTimer.stop();lifecycle.token=String(++lifecycle.serial);lifecycle.notice="BURNING // WAITING FOR OWNER";lifecycle.state="working";
        workTimer.restart();burnCommitRequested(lifecycle.key,lifecycle.token);return true;
    }
    function finishBurn(key,token,ok,reason=""){
        if(!burnWorking||lifecycle.key!==key||lifecycle.token!==token||typeof ok!=="boolean")return false;
        workTimer.stop();lifecycle.state=ok?"success":"failure";
        lifecycle.notice=ok?"BURN COMPLETE":(typeof reason==="string"&&reason.length?reason.slice(0,240):"BURN REFUSED");
        if(ok)resultTimer.restart();
        return true;
    }
    onBurnTargetKeyChanged:if(burnArmedState||burnState==="failure")cancelBurn()
    onVisibleChanged:if(!visible&&!burnWorking)cancelBurn()
    onAvailableChanged:if(!available&&burnArmedState)cancelBurn()
    onInteractiveChanged:if(!interactive&&burnArmedState)cancelBurn()
    onLegacyOwnerConfirmationChanged:if(legacyOwnerConfirmation&&!burnWorking)cancelBurn()
    Keys.onEscapePressed:event=>{if(!legacyOwnerConfirmation&&burnArmedState){cancelBurn();event.accepted=true;}}
    Connections{target:burn
        function onClicked(event){
            if(burn.receiptVisualLayer)burn.receiptVisualLayer.dispelFrom(burn,event.x,event.y);
            if(burn.burnState==="success"&&lifecycle.key!==burn.burnTargetKey){
                // A shared fixed button replaces its own old result only
                // when a new exact target is clicked. Keep the old Ash as a
                // separate, non-interactive fading receipt.
                localReceipts.active=true;
                const layer=localReceipts.item;
                if(layer&&layer.showReceipt(layer.capture(burn)))layer.dispelFrom(burn,event.x,event.y);
            }
        }
        function onLeftClicked(){burn.activateBurn(false)}function onRightClicked(){burn.activateBurn(true)}}
    Loader{
        id:localReceipts;parent:burn;anchors.fill:parent;z:7;active:false
        sourceComponent:BurnReceiptLayer{clip:false;onActiveCountChanged:if(activeCount===0)Qt.callLater(()=>{if(activeCount===0)localReceipts.active=false})}
    }
    Timer{id:armTimer;interval:8000;onTriggered:if(burn.burnArmedState)burn.cancelBurn()}
    Timer{id:resultTimer;interval:burn.successPresentationMs;onTriggered:if(burn.burnState==="success")burn.cancelBurn()}
    Timer{id:workTimer;interval:30000;onTriggered:if(burn.burnWorking)burn.finishBurn(lifecycle.key,lifecycle.token,false,"OUTCOME UNKNOWN // RECHECK TARGET")}
    // Preserve caller-owned two-step confirmation text (e.g. TASKS YES).
    property string confirmationLabel: ""
    label: confirmationLabel
    showLabel: confirmationLabel.length > 0
    labelPixelSize: 10
    contentPadding: 2
    Accessible.name: showLabel ? "Confirm deletion" : "Delete stored item"
    Accessible.description:legacyOwnerConfirmation?"":burnNotice
    Controls.ToolTip.visible: !legacyOwnerConfirmation && hovered && burnNotice.length>0
    Controls.ToolTip.text: burnNotice
    Controls.ToolTip.delay: 350

    // Confirmation text retains the ordinary ActionButton glow. The flame
    // instead uses the actual multicolor HASH mask, never the flat red tint.
    contentGlowSource: showLabel ? labelItem : null
    BurnAshFeedback {
        id:ash
        objectName:"burnAshFeedback"
        parent:burn
        anchors.fill:parent
        phase:burn.burnWorking?"running":burn.burnState==="success"?"success":burn.burnState==="failure"?"failure":"idle"
        reducedMotion:burn.reducedMotion
        visible:!burn.legacyOwnerConfirmation&&(burn.burnWorking||burn.burnTerminal)
        z:4
    }
    EnergyProgressFace {
        objectName:"burnLoadBar"
        parent:burn
        anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom
        anchors.margins:1;height:Math.max(3,Math.min(5,parent.height/6))
        phase:burn.burnWorking?"running":burn.burnState==="success"?"success":burn.burnState==="failure"?"failure":"idle"
        progressMode:"indeterminate";variant:"default";caption:""
        visualPlaybackRate:ash.playbackRate
        reducedMotion:burn.reducedMotion
        energyColor:Colors.orange;chassisColor:Colors.red
        visible:ash.visible
        z:5
    }
    Item {
        id: burnArtworkHost
        objectName: "burnArtworkHost"
        anchors.centerIn: parent
        width: Math.max(1,Math.min(burn.width,burn.height)-4)
        height: width
        visible: !burn.showLabel
        ArtworkHashGlow {
            objectName: "burnArtworkHashGlow"
            anchors.fill: glyph
            z: -1
            safeSource: glyph
            requestedVisible: burn.visible && !burn.showLabel && burn.contentGlowEnabled
                && glyph.status === Image.Ready
            stateOpacity: burn.available&&burn.armLight>0?Math.max(burn.effectiveContentGlowOpacity,burn.contentGlowIdleOpacity+(1-burn.contentGlowIdleOpacity)*burn.armLight):burn.effectiveContentGlowOpacity
        }
        Image {
            id: glyph
            objectName: "burnGlyph"
            anchors.fill: parent
            source: "../assets/icons/burn.svg"
            sourceSize: Qt.size(Math.ceil(width),Math.ceil(height))
            fillMode: Image.PreserveAspectFit
            smooth: true
            mipmap: false
        }
    }
}
