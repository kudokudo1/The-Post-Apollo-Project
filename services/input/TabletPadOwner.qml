import QtQuick
import Quickshell
import Quickshell.Io
import "ControlMenuActionPolicy.js" as Policy
Scope{
    id:root
    objectName:"tabletPadOwner"
    property var devices:[]
    property var draft:[]
    property string selectedId:""
    property int selectedMode:0
    property int selectedGroup:0
    property string status:"idle"
    property real generation:0
    property real sequence:0
    readonly property bool armed:status==="armed"&&worker.running&&generation>0
    readonly property bool busy:["starting","arming","disarming"].includes(status)
    readonly property var actions:["none"].concat(Policy.actions)
    readonly property var selected:devices.find(d=>d.identifier===selectedId)??null
    readonly property var group:selected?.groups?.find(g=>g.id===selectedGroup)??null
    readonly property var controls:{
        const result=[],g=group;if(!g)return result;
        for(const i of g.buttons)result.push({kind:"button",index:i,direction:0,label:"BUTTON "+i});
        for(const kind of ["ring","strip"])for(const i of g[kind+"s"])for(const d of [-1,1])result.push({kind:kind,index:i,direction:d,label:kind.toUpperCase()+" "+i+(d<0?" −":" +")});
        return result;
    }
    signal actionRequested(string action)
    function selectDevice(id){if(armed||busy||!devices.some(d=>d.identifier===id))return false;selectedId=id;selectedGroup=selected?.groups?.[0]?.id??0;selectedMode=0;return true;}
    function selectGroup(id){if(armed||busy||!selected?.groups?.some(g=>g.id===id))return false;selectedGroup=id;selectedMode=0;return true;}
    function selectMode(mode){if(armed||busy||!group||!Number.isInteger(mode)||mode<0||mode>=group.modes)return false;selectedMode=mode;return true;}
    function bindingKey(row){return [row.device,row.incarnation,row.group,row.mode,row.kind,row.index,row.direction].join("|");}
    function receipt(control,action){return {device:selectedId,incarnation:selected?.incarnation,group:selectedGroup,mode:selectedMode,kind:control.kind,index:control.index,direction:control.direction,action:action};}
    function actionFor(control){const key=bindingKey(receipt(control,"none"));return draft.find(row=>bindingKey(row)===key)?.action??"none";}
    function setAction(control,action){
        if(status!=="ready"||!selected||!group||!actions.includes(action)||!controls.some(c=>c.kind===control.kind&&c.index===control.index&&c.direction===control.direction))return false;
        const row=receipt(control,action),key=bindingKey(row),next=draft.filter(b=>bindingKey(b)!==key);
        if(action!=="none"){if(next.length>=64)return false;next.push(row);}draft=next;return true;
    }
    function discover(){
        if(worker.running||busy||armed)return false;
        devices=[];draft=[];selectedId="";generation=0;sequence=0;status="starting";worker.running=true;return true;
    }
    function arm(){
        if(status!=="ready"||!worker.running||!draft.length)return false;
        status="arming";worker.write(JSON.stringify({op:"arm",bindings:draft})+"\n");return true;
    }
    function disarm(){
        if(!worker.running)return false;
        generation=0;sequence=0;
        if(status==="armed"){status="disarming";worker.write('{"op":"disarm"}\n');}
        else {worker.running=false;status="idle";}
        return true;
    }
    function receive(line){
        try{
            const msg=JSON.parse(line);
            if(msg.event==="inventory"&&status==="starting"&&Array.isArray(msg.devices)){devices=msg.devices;status="ready";return;}
            if(msg.event==="armed"&&status==="arming"&&Number.isSafeInteger(msg.generation)&&msg.generation>0){generation=msg.generation;sequence=0;status="armed";return;}
            if(msg.event==="action"&&armed&&msg.generation===generation&&msg.sequence===sequence+1&&Policy.allowed(msg.action)){sequence=msg.sequence;actionRequested(msg.action);return;}
            if(msg.event==="refused"&&status==="arming"){generation=0;sequence=0;status="ready";return;}
            if(msg.event==="disarmed"||msg.event==="revoked"||msg.event==="unavailable"){
                generation=0;sequence=0;status=msg.event==="disarmed"?"idle":msg.event;worker.running=false;return;
            }
            // Unexpected or replayed input is never an action.
            generation=0;sequence=0;status="unavailable";worker.running=false;
        }catch(_){generation=0;sequence=0;status="unavailable";worker.running=false;}
    }
    Process{
        id:worker;running:false;stdinEnabled:true
        command:["python3","-B","-I",Quickshell.shellPath("services/input/TabletPadBridge.py")]
        stdout:SplitParser{onRead:line=>root.receive(line)}
        onExited:(code,status)=>{root.generation=0;root.sequence=0;if(root.status!=="idle"&&root.status!=="revoked")root.status="unavailable";}
    }
}
