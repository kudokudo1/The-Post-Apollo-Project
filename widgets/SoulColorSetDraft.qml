import QtQuick
import "SoulColorSetPolicy.js" as Policy
// One local catalog transaction. Navigation retains all working sets; explicit
// top Save admits the complete validated catalog, never a global palette.
QtObject{
    id:root
    property var record:Policy.initial()
    property var working:Policy.initial()
    property string selectedId:"set-1"
    property string name:"Color Set 1"
    property var colors:[]
    property int nextColorId:1
    property string selectedColorId:""
    readonly property var selectedColor:colors.find(c=>c.id===selectedColorId)??null
    property bool ready:false
    property bool saving:false
    property bool persisted:false
    readonly property bool savedReceipt:ready&&persisted&&!saving&&!dirty
    property string notice:""
    readonly property var selected:working.sets.find(s=>s.id===selectedId)??null
    readonly property var candidate:Policy.save(working,selectedId,name,colors,nextColorId)
    readonly property bool dirty:!candidate||JSON.stringify(candidate.record)!==JSON.stringify(record)
    readonly property bool maySave:ready&&!saving&&!!candidate
    readonly property bool mayAdd:!saving&&colors.length<Policy.MAX_COLORS&&nextColorId<1000000000
    readonly property var choices:working.sets.map(s=>({id:s.id,name:s.id===selectedId?name:s.name})).concat([{id:"",name:"New Color Set…"}])
    signal saveRequested(var candidate)
    function activate(id){
        const s=working.sets.find(v=>v.id===id);if(!s)return false;
        selectedId=s.id;name=s.name;colors=JSON.parse(JSON.stringify(s.colors));nextColorId=working.nextColorId;selectedColorId=colors[0]?.id??"";return true;
    }
    function restore(value){
        const valid=Policy.normalize(value);if(!valid)return false;
        record=valid;working=JSON.parse(JSON.stringify(valid));persisted=true;return activate(working.sets[0].id);
    }
    function syncActive(){
        const c=candidate;
        if(!c){notice="VALID UNIQUE SET NAME REQUIRED";return false;}
        working=c.record;return true;
    }
    function selectSet(id){
        if(saving)return false;
        if(id===selectedId)return true;
        if(!syncActive())return false;
        if(id===""){
            if(working.sets.length>=Policy.MAX_SETS){notice="COLOR SET LIMIT";return false;}
            let title="Color Set "+working.nextId,suffix=1;
            while(working.sets.some(s=>s.name.toLowerCase()===title.toLowerCase()))title="Color Set "+working.nextId+" ("+(suffix++)+")";
            const c=Policy.save(working,"",title,[],nextColorId);
            if(!c)return false;working=c.record;activate(c.id);notice="NEW COLOR SET // SAVE SET";return true;
        }
        if(!activate(id))return false;notice="COLOR SET LOADED";return true;
    }
    function setName(value){if(saving||typeof value!=="string"||value.length>48)return false;name=value;return true;}
    function addColor(hex,alpha){
        const c=Policy.color(hex,alpha);if(!c||!mayAdd){notice="COLOR LIMIT OR INVALID INK";return false;}
        const existing=colors.find(v=>v.hex===c.hex&&v.alpha===c.alpha);
        if(existing){selectedColorId=existing.id;notice="COLOR ALREADY IN SET";return true;}
        const entry={id:"ink-"+nextColorId++,name:c.alpha===0?"Transparent":c.hex,hex:c.hex,alpha:c.alpha};
        colors=colors.concat([entry]);selectedColorId=entry.id;notice="COLOR ADDED // SAVE SET";return true;
    }
    function chooseColor(i,ink){
        if(!Number.isInteger(i)||i<0||i>=colors.length||!ink)return false;
        const c=colors[i];selectedColorId=c.id;if(c.alpha===0)return ink.selectSlot("transparent");
        return ink.sampleRgba(parseInt(c.hex.slice(1,3),16),parseInt(c.hex.slice(3,5),16),parseInt(c.hex.slice(5),16),255);
    }
    function renameColor(id,label){
        const n=typeof label==="string"?label.trim():"",i=colors.findIndex(c=>c.id===id);
        if(saving||i<0||!Policy.validName(n))return false;
        const next=colors.slice();next[i]=Object.assign({},next[i],{name:n});colors=next;notice="COLOR RENAMED // SAVE SET";return true;
    }
    function moveColor(id,toIndex){
        const i=colors.findIndex(c=>c.id===id);
        if(saving||i<0||!Number.isInteger(toIndex)||toIndex<0||toIndex>=colors.length)return false;
        if(i===toIndex)return true;
        const next=colors.slice(),moved=next.splice(i,1)[0];next.splice(toIndex,0,moved);colors=next;selectedColorId=id;notice="COLORS REORDERED // SAVE SET";return true;
    }
    function removeColor(id){
        const i=colors.findIndex(c=>c.id===id);if(saving||i<0)return false;
        const next=colors.slice();next.splice(i,1);colors=next;
        if(selectedColorId===id)selectedColorId=colors[Math.min(i,colors.length-1)]?.id??"";
        notice="COLOR REMOVED // SAVE SET";return true;
    }
    function moveSet(id,toIndex){
        if(saving||!syncActive())return false;
        const i=working.sets.findIndex(s=>s.id===id);
        if(i<0||!Number.isInteger(toIndex)||toIndex<0||toIndex>=working.sets.length)return false;
        if(i===toIndex)return true;
        const next=JSON.parse(JSON.stringify(working)),moved=next.sets.splice(i,1)[0];next.sets.splice(toIndex,0,moved);working=next;
        notice="SETS REORDERED // SAVE SET";return true;
    }
    function removeSet(id,confirmed=false){
        if(saving||!syncActive())return false;
        const i=working.sets.findIndex(s=>s.id===id);
        if(i<0||working.sets.length<=1){notice="RETAIN AT LEAST ONE SET";return false;}
        if(working.sets[i].colors.length&&!confirmed){notice="CONFIRM NONEMPTY SET REMOVAL";return false;}
        const next=JSON.parse(JSON.stringify(working));next.sets.splice(i,1);working=next;
        if(id===selectedId)activate(working.sets[Math.min(i,working.sets.length-1)].id);
        notice="SET REMOVED // SAVE SET";return true;
    }
    function cancelEdits(confirmed=false){
        if(saving||!confirmed)return false;
        const prior=selectedId;working=JSON.parse(JSON.stringify(record));
        activate(working.sets.some(s=>s.id===prior)?prior:working.sets[0].id);
        notice="UNSAVED CATALOG EDITS DISCARDED";return true;
    }
    function save(){
        if(!maySave){notice="SAVE UNAVAILABLE // NAME OR STORAGE";return false;}
        const submitted=candidate;saving=true;notice="SAVING COLOR SET CATALOG";saveRequested(submitted);return true;
    }
    function acceptSaved(candidate){
        const valid=Policy.normalize(candidate?.record),s=valid?.sets.find(v=>v.id===candidate.id);
        if(!saving||!s)return false;
        const keepColor=selectedColorId;record=valid;working=JSON.parse(JSON.stringify(valid));activate(s.id);
        if(colors.some(c=>c.id===keepColor))selectedColorId=keepColor;
        saving=false;persisted=true;notice="COLOR SET SAVED";return true;
    }
    function refuseSave(reason){saving=false;persisted=false;notice=reason;return false;}
}
