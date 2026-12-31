import QtQuick
import "../components"

SoulPopup {
    id:settings
    objectName:"cameraSettingsPopup"
    required property var cameraOwner
    property string page:"main"
    contextActive:cameraOwner.menuOpen
    title:page==="preferences"?"SOUL // PREFERENCES":page==="shortcuts"?"SOUL // SHORTCUTS":"SOUL // CAMERA"
    prismContextLabel:"CAMERA SETTINGS"
    prismContextExplanation:"Configure explicit local webcam acquisition, preview-only composition guidelines, and Camera keyboard controls."
    closeObjectName:"cameraSettingsClose"
    sizeLevel:2
    maximumHeight:Math.min(naturalHeight,Math.max(0,parent.height-94))
    compactTop:Math.max(6,parent.height-maximumHeight-80)
    onCloseRequested:open=false
    onOpenChanged:if(open)forceActiveFocus()
    Keys.onEscapePressed:event=>{if(!closePrismHelp())open=false;event.accepted=true;}
    Column{width:parent.width;spacing:4
        ModeButton{visible:settings.page==="main";objectName:"cameraSettingsPreferences";width:parent.width;height:28;textOnly:true;bordered:true;labelText:"PREFERENCES";onTriggered:settings.page="preferences"}
        ModeButton{visible:settings.page==="main";objectName:"cameraSettingsKeyboard";width:parent.width;height:28;textOnly:true;bordered:true;labelText:"KEYBOARD SHORTCUTS";onTriggered:settings.page="shortcuts"}
        BackDaggerButton{visible:settings.page!=="main";objectName:"cameraSettingsBack";width:parent.width;height:27;Accessible.name:"Back to Camera settings";onBackRequested:settings.page="main"}
        Column{visible:settings.page==="preferences";width:parent.width;spacing:4
            StarCheckModeButton{objectName:"cameraShutterSound";width:parent.width;height:28;textOnly:true;bordered:true;labelText:"SHUTTER SOUND";selected:cameraOwner.webcamShutterSound;onTriggered:cameraOwner.webcamShutterSound=!cameraOwner.webcamShutterSound}
            StarCheckModeButton{objectName:"cameraCompositionToggle";width:parent.width;height:28;textOnly:true;bordered:true;labelText:"COMPOSITION GUIDELINES";selected:cameraOwner.webcamGuideLines;onTriggered:cameraOwner.webcamGuideLines=!cameraOwner.webcamGuideLines}
            StarCheckModeButton{objectName:"cameraRecordAudio";width:parent.width;height:28;textOnly:true;bordered:true;labelText:"RECORD AUDIO";selected:cameraOwner.webcamRecordAudio;interactive:!cameraOwner.recording&&!cameraOwner.webcamCountdownArmed;onTriggered:cameraOwner.webcamRecordAudio=!cameraOwner.webcamRecordAudio}
            SoulPopupText{width:parent.width;wrapMode:Text.WordWrap;font.pixelSize:9;color:Colors.cyan;text:"Audio uses the default microphone only when explicitly recording video. Guidelines are preview-only."}
        }
        Column{visible:settings.page==="shortcuts";width:parent.width;spacing:3
            SoulPopupText{width:parent.width;text:"GENERAL";font.pixelSize:11;color:Colors.cyan}
            SoulPopupText{objectName:"cameraShortcutGeneral";width:parent.width;text:"TAB / SHIFT+TAB // MODE\nARROWS // SELECT CONTROLS\nENTER // ACTIVATE\nESC // CLOSE / DISMISS\nCTRL+? // SHORTCUTS";font.pixelSize:10;color:Colors.white;wrapMode:Text.Wrap}
            SoulPopupText{width:parent.width;text:"CAMERA";font.pixelSize:11;color:Colors.cyan}
            SoulPopupText{width:parent.width;text:"P // PICTURE\nR // VIDEO\nT // TAKE / RECORD / STOP\nC // GUIDELINES";font.pixelSize:10;color:Colors.white;wrapMode:Text.Wrap}
            SoulPopupText{width:parent.width;text:"GALLERY";font.pixelSize:11;color:Colors.cyan}
            SoulPopupText{width:parent.width;text:"CTRL+G // TOGGLE GALLERY\nARROWS // PREVIOUS / NEXT";font.pixelSize:10;color:Colors.white;wrapMode:Text.Wrap}
        }
    }
}
