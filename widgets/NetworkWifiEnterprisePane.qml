import QtQuick
import "../components"

// Actual shared EAP editor, preflight offer contains only exact AP metadata.
// Each new draft is mounted for this observed connection intent and retired
// on cancellation, supersession or submit. No credentials are read back.
Column {
    id:pane
    required property var actionOwner
    readonly property var offer:actionOwner.enterpriseOffer
    property string selectedAp:""
    property string documentSelectionRole:"exclude"
    spacing:5
    readonly property var target:offer?.accessPoints.find(r=>r.path===selectedAp)??null
    Component.onCompleted:if(offer?.accessPoints.length===1)selectedAp=offer.accessPoints[0].path
    NetworkHashText{width:parent.width;text:"ENTERPRISE WI-FI // SELECT ACCESS POINT";font.pixelSize:10;color:Colors.cyan;wrapMode:Text.Wrap}
    Repeater{model:pane.offer?.accessPoints??[]
        NetworkSettingsModeButton{required property var modelData;required property int index;objectName:"networkFirstEnterpriseAp_"+index;width:parent.width;height:27;textOnly:true;bordered:true;labelText:modelData.bssid;selected:pane.selectedAp===modelData.path;onTriggered:pane.selectedAp=modelData.path}
    }
    QtObject{id:editorOwner;readonly property bool busy:!pane.actionOwner.needsEnterprise;readonly property bool outcomeUnknown:false}
    NetworkEnterpriseSettings{id:eap;objectName:"networkFirstEnterpriseSettings";width:parent.width;profile:pane.offer?.template;owner:editorOwner;creating:true;wifiSecurityTarget:"wpa-eap"}
    NetworkHashText{width:parent.width;text:"No current link is disconnected before Connect. NetworkManager may save entered credentials.";font.pixelSize:9;color:Colors.yellow;wrapMode:Text.Wrap}
    Row{width:parent.width;height:28;spacing:4
        ActionButton{objectName:"networkFirstEnterpriseCancel";width:(parent.width-4)/2;height:parent.height;label:"CANCEL";accentColor:Colors.red;washSafePerimeter:true;perimeterGlowEnabled:true;onTriggered:{eap.clearSecrets();pane.actionOwner.cancelEnterprise()}}
        NetworkSettingsModeButton{objectName:"networkFirstEnterpriseConnect";width:(parent.width-4)/2;height:parent.height;textOnly:true;bordered:true;labelText:"CONNECT";interactive:!!pane.target&&eap.request()!==null;onTriggered:{const d=eap.request(),ap=pane.target;if(d&&ap){eap.clearSecrets();pane.actionOwner.submitEnterprise(ap,d)}}}
    }
}
