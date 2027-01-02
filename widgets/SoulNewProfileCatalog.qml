import QtQuick
import Quickshell
import Quickshell.Io
Item {
    id:root
    visible:false
    property var profiles:[]
    property bool loaded:false
    property string notice:"READING INSTALLED ICC PROFILES"
    Component.onCompleted:worker.running=true
    Timer{id:deadline;interval:5000;running:worker.running;onTriggered:{worker.running=false;root.notice="ICC CATALOG UNAVAILABLE // USE LOCAL ICC";root.loaded=true;}}
    Process {
        id:worker
        command:["/usr/bin/python3","-B",Quickshell.shellPath("scripts/soul/color_profile_catalog.py")]
        stdout:StdioCollector{id:reply}
        onExited:code=>{
            let v=null;try{v=JSON.parse(reply.text)}catch(error){}
            if(code!==0||!v?.ok||!Array.isArray(v.profiles)||v.profiles.length>24){root.notice="ICC CATALOG UNAVAILABLE // USE LOCAL ICC";root.loaded=true;return;}
            root.profiles=v.profiles.filter(p=>typeof p.id==="string"&&typeof p.label==="string"&&["RGB","CMYK"].includes(p.space)&&typeof p.available==="boolean"&&(!p.available||typeof p.name==="string"&&/^[0-9a-f]{64}$/.test(p.digest)))
                .map(p=>Object.freeze(Object.assign({},p,{caption:p.available?p.name:p.label+" // NOT INSTALLED"})));
            root.loaded=true;root.notice="INSTALLED LOCAL COLOR PROFILES";
        }
    }
}
