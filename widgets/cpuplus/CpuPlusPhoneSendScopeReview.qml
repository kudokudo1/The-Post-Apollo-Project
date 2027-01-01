import QtQuick
import "../../components"
import "../../services/connections/ConnectionsReviewPolicy.js" as ReviewPolicy

// Display of two independent scopes from the actual closed Connections broker.
// Selecting a scope only reviews its requirements; never issues/requests grants.
Column {
    id: scope
    required property var requirement
    property string selectedConsumer: "social-phone"
    readonly property var scopePreview: ReviewPolicy.phoneScope(requirement,selectedConsumer)
    spacing: 5
    onRequirementChanged: selectedConsumer = "social-phone"
    QuietText {
        width:parent.width
        text:"SELECT ONE SEND SCOPE // REVIEW SEPARATELY"
        color:Colors.cyan
        wrapMode:Text.WordWrap
        font.pixelSize:10
    }
    ModeButton {
        objectName:"phoneSocialScope"
        width:parent.width;height:30;textOnly:true;bordered:true;labelText:"SOCIAL PHONE"
        selected:scope.selectedConsumer==="social-phone"
        interactive:scope.scopePreview.known
        onTriggered:scope.selectedConsumer="social-phone"
    }
    ModeButton {
        objectName:"phoneNotificationsScope"
        width:parent.width;height:30;textOnly:true;bordered:true;labelText:"NOTIFICATIONS PHONE"
        selected:scope.selectedConsumer==="notifications-phone"
        interactive:scope.scopePreview.known
        onTriggered:scope.selectedConsumer="notifications-phone"
    }
    QuietText {
        objectName:"phoneScopeSource"
        width:parent.width
        text:scope.scopePreview.known?scope.scopePreview.source:"REVIEW UNAVAILABLE"
        color:Colors.white;font.pixelSize:10;wrapMode:Text.WordWrap
    }
    QuietText {
        width:parent.width
        text:scope.scopePreview.known?scope.scopePreview.route:""
        color:Colors.cyan;font.pixelSize:9;wrapMode:Text.WordWrap
    }
    QuietText {
        width:parent.width
        text:scope.scopePreview.known?scope.scopePreview.status:"NO VERIFIED PROVIDER REQUIREMENT"
        color:Colors.orange;font.pixelSize:9;wrapMode:Text.WordWrap
    }
    QuietText {
        width:parent.width
        text:"REQUIRED: SIGN-IN + ACTIVE SEAT; INDEPENDENT CUSTODIAN; ENROLLED PROVIDER AND PHONE; EXACT PER-SEND REVIEW, DURABLE RESERVATION AND RECOVERY. READ ACCESS OR PAIRING DOES NOT GRANT SEND."
        wrapMode:Text.WordWrap;font.pixelSize:9;color:Colors.white
    }
}
