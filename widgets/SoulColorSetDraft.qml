import QtQuick
import "SoulColorSetPolicy.js" as Policy
// Independent artist color sets. None of these records is the Hologram palette.
QtObject{
    id:root
    property var record:Policy.initial()
    property string selectedId:"set-1"
    property string name:"Color Set 1"
    property var colors:[]
    property bool ready:false
    property bool saving:false
    property string notice:""
    readonly property var selected:record.sets.find(s=>s.id===selectedId)??null
    readonly property bool dirty:!selected||name!==selected.name||JSON.stringify(colors)!==JSON.stringify(selected.colors)
    readonly property bool maySave:ready&&!saving&&!!Policy.save(record,selectedId,name,colors)
    readonly property bool mayAdd:!saving&&colors.length<Policy.MAX_COLORS
    readonly property var choices:record.sets.map(s=>({id:s.id,name:s.name})).concat([{id:"",name:"New Color Set…"}])
    signal saveRequested(var candidate)
    function restore(value){
        const valid=Policy.normalize(value);if(!valid)return false;
        record=valid;selectedId=record.sets[0].id;name=record.sets[0].name;colors=JSON.parse(JSON.stringify(record.sets[0].colors));return true;
    }
    function selectSet(id){
        if(saving)return false;
        if(id===selectedId)return true;
        if(dirty){notice="SAVE CURRENT SET FIRST";return false;}
        if(id===""){
            if(record.sets.length>=Policy.MAX_SETS){notice="COLOR SET LIMIT";return false;}
            selectedId="";name="Color Set "+record.nextId;colors=[];notice="NEW COLOR SET DRAFT";return true;
        }
        const s=record.sets.find(v=>v.id===id);if(!s)return false;
        selectedId=id;name=s.name;colors=JSON.parse(JSON.stringify(s.colors));notice="COLOR SET LOADED";return true;
    }
    function setName(value){if(saving||typeof value!=="string"||value.length>48)return false;name=value;return true;}
    function addColor(hex,alpha){
        const c=Policy.color(hex,alpha);if(!c||!mayAdd){notice="COLOR LIMIT OR INVALID INK";return false;}
        if(colors.some(v=>v.hex===c.hex&&v.alpha===c.alpha)){notice="COLOR ALREADY IN SET";return true;}
        colors=colors.concat([c]);notice="COLOR ADDED // SAVE SET";return true;
    }
    function chooseColor(i,ink){
        if(!Number.isInteger(i)||i<0||i>=colors.length||!ink)return false;
        const c=colors[i];if(c.alpha===0)return ink.selectSlot("transparent");
        return ink.sampleRgba(parseInt(c.hex.slice(1,3),16),parseInt(c.hex.slice(3,5),16),parseInt(c.hex.slice(5),16),255);
    }
    function save(){
        if(!maySave){notice="SAVE UNAVAILABLE // NAME OR STORAGE";return false;}
        const candidate=Policy.save(record,selectedId,name,colors);
        saving=true;notice="SAVING COLOR SET";saveRequested(candidate);return true;
    }
    function acceptSaved(candidate){
        const valid=Policy.normalize(candidate?.record),s=valid?.sets.find(v=>v.id===candidate.id);
        if(!saving||!s)return false;
        record=valid;selectedId=s.id;name=s.name;colors=JSON.parse(JSON.stringify(s.colors));saving=false;notice="COLOR SET SAVED";return true;
    }
    function refuseSave(reason){saving=false;notice=reason;return false;}
}
