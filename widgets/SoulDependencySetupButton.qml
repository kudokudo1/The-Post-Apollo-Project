import QtQuick
import Quickshell
import Quickshell.Io

// The button opens only an explicit, trusted package review; the package
// owner controls admission, authorization and verification outside QML.
SoulSettingsModeButton{
    id:root
    objectName:"soulIssDependencySetup"
    property string status:""
    textOnly:true;labelFontSize:9;labelText:review.running?"CHECKING":status==="ready"?"SGP4 READY":"SETUP SGP4"
    enabled:!review.running
    onTriggered:if(!review.running){status="";review.running=true;}
    Process{
        id:review
        command:["/usr/bin/python3","-I",Quickshell.shellPath("scripts/setup/dependencies.py"),"--launch","soul-iss"]
        stdout:StdioCollector{id:reply}
        onExited:code=>{
            try{const r=JSON.parse(reply.text);root.status=r.state==="ready"?"ready":r.state==="review-requested"?"review-requested":r.reason||r.state||"UNAVAILABLE";}
            catch(e){root.status="SETUP UNAVAILABLE";}
        }
    }
}
