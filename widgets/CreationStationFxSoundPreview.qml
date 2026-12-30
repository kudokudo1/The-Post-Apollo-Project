import QtQuick
import "../services/sounds" as Sounds

// Loaded only by the explicit Audition button, never selecting an FX source.
// Uses the existing H7 owner, current mute/rate/gain policy and exact receipt.
Item {
    id:preview
    objectName:"creationStationFxSoundAudition"
    readonly property bool feedbackEnabled:Sounds.SemanticSoundService.profile.enabled
    property string requestId:""
    property string outcome:"NOT REQUESTED"
    function audition(tone) {
        const id=Sounds.SemanticSoundService.preview(tone);
        if(!id){outcome=Sounds.SemanticSoundService.lastAdmission;return false;}
        requestId=id;outcome="REQUESTED";return true;
    }
    Connections {
        target:Sounds.SemanticSoundService
        function onReceipt(id,event,state){if(id===preview.requestId)preview.outcome=state;}
    }
}
