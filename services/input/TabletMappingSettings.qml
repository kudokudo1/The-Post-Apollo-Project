import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id:owner
    property var devices:[]
    property var outputs:[]
    property string status:"idle"
    property bool exited:false
    property bool received:false
    property int exitCode:-1
    property string response:""
    property string selectedDeviceId:""
    property string selectedOutputName:""
    property var stagedMatrix:null
    property string mappingKind:"output"
    property var regionDraft:null
    readonly property var stagedMapping:!selectedOutput?null:mappingKind==="output"?({kind:"output",output:selectedOutput.name}):regionDraft?({kind:"region",region:regionDraft}):null
    readonly property var selectedDevice:devices.find(d=>d.identifier===selectedDeviceId)??null
    readonly property var selectedOutput:outputs.find(o=>o.name===selectedOutputName)??null
    readonly property bool busy:reader.running
    // The independent guardian is not yet installed/qualified. Read-only
    // inventory and local four-corner draft must never trigger host writes.
    readonly property bool previewAvailable:false
    readonly property bool canCalibrate:!!selectedDevice?.verified&&!!selectedOutput&&selectedOutput.generation>0&&selectedOutput.transform==="normal"&&selectedDevice.mapping?.kind==="output"&&selectedDevice.mapping.output===selectedOutput.name&&Array.isArray(selectedDevice.matrix)&&devices.length===1&&mappingKind==="output"
    function selectDevice(id){if(!devices.some(d=>d.identifier===id))return false;selectedDeviceId=id;stagedMatrix=null;return true;}
    function selectOutput(name){if(!outputs.some(o=>o.name===name))return false;selectedOutputName=name;stagedMatrix=null;mappingKind="output";regionDraft=null;return true;}
    function setMappingKind(kind){if(!["output","region"].includes(kind)||!selectedOutput)return false;mappingKind=kind;stagedMatrix=null;if(kind==="region"){const r=selectedOutput.rect;regionDraft=[r.x,r.y,r.width,r.height];}else regionDraft=null;return true;}
    function stageRegion(x,y,w,h){
        const r=selectedOutput?.rect,values=[x,y,w,h];
        if(mappingKind!=="region"||!r||!values.every(v=>Number.isSafeInteger(v))||w<1||h<1||x<r.x||y<r.y||x+w>r.x+r.width||y+h>r.y+r.height)return false;
        regionDraft=values;return true;
    }
    function recordCalibration(matrix){if(!canCalibrate||!Array.isArray(matrix)||matrix.length!==6)return false;stagedMatrix=matrix.slice();return true;}
    function refresh(){if(busy)return false;devices=[];outputs=[];stagedMatrix=null;status="reading";exited=false;received=false;exitCode=-1;response="";reader.running=true;return true;}
    function accept(raw){
        try{
            const data=JSON.parse(raw);
            if(data.version!==1||data.status!=="sampled"||!Array.isArray(data.devices)||!Array.isArray(data.outputs))throw Error("invalid");
            devices=data.devices;outputs=data.outputs;status="sampled";
            if(!selectedDevice)selectedDeviceId="";
            if(!selectedOutput)selectedOutputName="";
        }catch(_){status="unavailable";devices=[];outputs=[];}
    }
    function finish(){if(!exited||!received)return;if(exitCode===0)accept(response);else status="unavailable";response="";}
    Process{
        id:reader;running:false;command:["python3","-B","-I",Quickshell.shellPath("services/input/SwayTabletInventory.py")]
        stdout:StdioCollector{onStreamFinished:{owner.response=text;owner.received=true;owner.finish()}}
        onExited:(code,status)=>{owner.exitCode=code;owner.exited=true;owner.finish()}
    }
}
