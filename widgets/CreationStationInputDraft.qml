import QtQuick
import "../components"

QtObject {
    id:draft
    objectName:"creationStationInputDraft"
    readonly property var families:[
        {id:"prompt",label:"Prompt",reference:"PromptComposerField / PromptTextEditor · shared Forest prompt",detail:"Native multiline or compact editor"},
        {id:"search",label:"Search",reference:"ApolloHubNotesMini · PromptCompactInput + microscope",detail:"Local query field; no search provider"},
        {id:"message",label:"Message",reference:"ConversationFeed · native conversationInput / Send chassis",detail:"Shared compact input specimen of Social message geometry; no conversation owner"},
        {id:"cherry",label:"Cherry",reference:"CherryCompactSurface / ForestW · ForestPromptComposerField + PromptComposerRow",detail:"Actual mechanical prompt and two-slot media bay; attachment, microphone and model execution are not admitted"}
    ]
    property string selectedFamily:"prompt"
    property var authored:({})
    property var drafts:({})
    property var localSubmissions:({})
    property QtObject editHistory:CreationStationEditHistory {
        scope:draft.selectedFamily
        capture:()=>draft.spec
        restore:value=>draft.restoreAuthoring(value)
    }
    property string historyNotice:""
    readonly property bool canUndoEdit:editHistory.canUndo
    readonly property bool canRedoEdit:editHistory.canRedo
    function beginHistoryGesture(){return editHistory.begin();}
    function endHistoryGesture(){return editHistory.end();}
    function undoEdit(){historyNotice="";return editHistory.traverse(false); }
    function redoEdit(){historyNotice="";return editHistory.traverse(true); }
    function restoreAuthoring(value){
        if(!value||typeof value!=="object")return false;
        if(value.singleLine&&/[\r\n\u0085\u2028\u2029]/.test(text)){historyNotice="UNDO/REDO REFUSED // clear or edit multiline sample first";return false;}
        resetVoiceMode();
        if(!value.slot&&slotSeated)toggleSampleSlot();
        authored=Object.assign({},authored,{[selectedFamily]:value});
        // History never silently truncates or replaces the local text draft.
        return true;
    }
    property var localSlots:({})
    readonly property bool slotSeated:localSlots[selectedFamily]===true
    property var voicePreview:({mode:1,active:false,count:0,last:"Idle"})
    readonly property var buttonRoles:[
        {id:"submit",label:"Submit",key:"primary"},{id:"select",label:"Select All",key:"select"},
        {id:"clear",label:"Clear",key:"clear"},{id:"sample",label:"Sample text",key:"sample"},{id:"slot",label:"Sample slot",key:"slot"}].concat(selectedFamily==="cherry"?[
        {id:"talk",label:"Talk key",key:"talk"},{id:"stop",label:"Stop key",key:"stop"},{id:"dictate",label:"Dictate key",key:"dictate"}]:[])
    function isVoiceRole(id){return ["talk","stop","dictate"].includes(id);}
    readonly property var speechKeyRecipe:spec.buttonOrder.filter(id=>isVoiceRole(id)&&buttonEnabled(id)).map(id=>{
        const b=buttonStyle(id);return {mode:["talk","stop","dictate"].indexOf(id),label:b.label,weight:b.width,ink:b.accent,fill:b.fill};
    })
    function role(id){return buttonRoles.find(r=>r.id===id);}
    function buttonEnabled(id){const r=role(id);return !!r&&spec[r.key]===true;}
    function addButton(id){const r=role(id);return !!r&&!buttonEnabled(id)&&edit(r.key,true);}
    function removeButton(id){
        const r=role(id);if(!r||!buttonEnabled(id))return false;
        if(id==="slot"&&slotSeated)toggleSampleSlot();
        if(isVoiceRole(id))resetVoiceMode();
        return edit(r.key,false);
    }
    function moveButton(id,direction){
        endHistoryGesture();const before=editHistory.snap(),order=spec.buttonOrder.slice(), i=order.indexOf(id);
        if(i<0||!buttonEnabled(id)||![1,-1].includes(direction))return false;
        let j=i+direction;while(j>=0&&j<order.length&&(!buttonEnabled(order[j])||isVoiceRole(order[j])!==isVoiceRole(id)))j+=direction;
        if(j<0||j>=order.length)return false;
        [order[i],order[j]]=[order[j],order[i]];
        authored=Object.assign({},authored,{[selectedFamily]:Object.assign({},spec,{buttonOrder:order})});
        editHistory.record(before);return true;
    }
    function buttonStyle(id){return spec.buttonStyles[id]??null;}
    function editButton(id,key,value,textGesture=false){
        if(!role(id))return false;
        if(key==="label"){if(typeof value!=="string"||value.length>24||/[\r\n\u2028\u2029]/.test(value))return false;}
        else if(key==="width"){if(!Number.isInteger(value)||value<40||value>120)return false;}
        else if(key==="accent"||key==="fill"){if(typeof value!=="string"||!/^#[0-9a-fA-F]{6}$/.test(value))return false;}
        else return false;
        if(textGesture){if(editHistory.gesture===null)beginHistoryGesture();}else endHistoryGesture();
        const before=editHistory.snap(),styles=Object.assign({},spec.buttonStyles,{[id]:Object.assign({},buttonStyle(id),{[key]:value})});
        authored=Object.assign({},authored,{[selectedFamily]:Object.assign({},spec,{buttonStyles:styles})});
        editHistory.record(before);return true;
    }
    function toggleSampleSlot(){localSlots=Object.assign({},localSlots,{[selectedFamily]:!slotSeated});return true;}
    function insertSample(){return editText("Sample input");}
    function selectVoice(mode){
        if(selectedFamily!=="cherry"||voicePreview.active||![0,1,2].includes(mode))return false;
        voicePreview=Object.assign({},voicePreview,{mode,last:["Talk selected","Idle","Dictate selected"][mode]});return true;
    }
    function activateVoice(){
        if(selectedFamily!=="cherry"||voicePreview.mode===1)return false;
        const wasActive=voicePreview.active,mode=voicePreview.mode;
        voicePreview={mode:wasActive?1:mode,active:!wasActive,count:voicePreview.count+1,
            last:wasActive?"Stop (local preview)":mode===0?"Talk (local preview)":"Dictate (local preview)"};
        return true;
    }
    function resetVoiceMode(){if(voicePreview.active)stopVoicePreview();else if(voicePreview.mode!==1)voicePreview=Object.assign({},voicePreview,{mode:1,last:"Idle"});}
    function stopVoicePreview(){
        if(voicePreview.active)voicePreview={mode:1,active:false,count:voicePreview.count+1,last:"Stopped on leaving preview"};
    }
    readonly property var spec:authored[selectedFamily]??defaults(selectedFamily)
    readonly property string text:drafts[selectedFamily]??""
    readonly property var receipt:localSubmissions[selectedFamily]??({count:0,length:0})
    function defaults(id){
        const compact=id==="search"||id==="message",message=id==="message";
        const style=(label,width,accent)=>({label,width,accent:String(accent),fill:String(Colors.black)});
        const buttonStyles={submit:style(id==="search"?"Find":message||id==="cherry"?"Send":"Submit",id==="cherry"?86:76,Colors.cyan),
            select:style("Select All",75,Colors.cyan),clear:style("Clear",60,Colors.orange),
            sample:style("Sample text",88,Colors.cyan),slot:style("Sample slot",88,Colors.blue),
            talk:style("TALK",40,Colors.cyan),stop:style("STOP",40,Colors.white),dictate:style("DICTATE",40,Colors.omnitrix)};
        return {height:id==="cherry"?116:message?54:id==="search"?30:76,width:id==="cherry"?440:320,
            radius:0,borderWidth:1,focusWidth:message||id==="search"?1:2,padding:message?14:id==="search"?5:11,fontSize:message?14:id==="search"?12:16,
            fontFamily:"GohuFont 11 Nerd Font Mono",placeholder:id==="search"?"SEARCH LOCAL RECORDS":message?"MESSAGE...":id==="cherry"?"MESSAGE TO CHERRY":"ENTER PROMPT...",
            fill:String(message?Colors.dark:Colors.black),ink:String(message?Colors.white:Colors.magenta),
            idle:String(Colors.cyan),hover:String(message?Colors.cyan:Colors.orange),focus:String(message?Colors.orange:Colors.magenta),
            selection:String(message?Colors.orange:id==="search"?Colors.yellow:Colors.magenta),selectedInk:String(Colors.black),
            placeholderInk:String(message?Colors.cyan:Colors.magenta),singleLine:compact,primary:true,clear:true,select:true,enterSubmits:compact,
            microscope:id==="search",mechanical:id==="cherry",mediaBay:id==="cherry",
            sample:false,slot:false,talk:id==="cherry",stop:id==="cherry",dictate:id==="cherry",primaryPlacement:"inline",
            buttonOrder:["submit","select","clear","sample","slot","talk","stop","dictate"],buttonStyles,
            bayRecess:String(Colors.forestPlastic("post-apollo-black").recess),bayRim:String(Colors.white),bayUpper:String(Colors.cyan),bayLower:String(Colors.magenta)};
    }
    function choose(id){if(!families.some(row=>row.id===id))return false;if(id!==selectedFamily){endHistoryGesture();stopVoicePreview();historyNotice="";}selectedFamily=id;return true;}
    function edit(key,value,textGesture=false){
        const ranges={height:[selectedFamily==="cherry"&&spec.mechanical?108:28,190],width:[selectedFamily==="cherry"&&spec.mechanical?390:160,620],radius:[0,40],borderWidth:[0,6],focusWidth:[0,6],padding:[2,24],fontSize:[8,28]};
        if(Object.prototype.hasOwnProperty.call(ranges,key)){
            if(!Number.isInteger(value)||value<ranges[key][0]||value>ranges[key][1])return false;
        }else if(["fill","ink","idle","hover","focus","selection","selectedInk","placeholderInk"].includes(key)){
            if(typeof value!=="string"||!/^#[0-9a-fA-F]{6}$/.test(value))return false;
        }else if(["bayRecess","bayRim","bayUpper","bayLower"].includes(key)){
            if(selectedFamily!=="cherry"||typeof value!=="string"||!/^#[0-9a-fA-F]{6}$/.test(value))return false;
        }else if(key==="placeholder"){
            if(typeof value!=="string"||value.length>96||/[\r\n\u2028\u2029]/.test(value))return false;
        }else if(key==="primaryPlacement"){if(!["inline","rail"].includes(value))return false;
        }else if(key==="fontFamily"){
            if(typeof value!=="string"||value.length>128||/[\r\n\u2028\u2029]/.test(value))return false;
        }else if(["singleLine","primary","clear","select","enterSubmits","microscope","mechanical","mediaBay","sample","slot","talk","stop","dictate"].includes(key)){
            if(typeof value!=="boolean"
                ||(key==="microscope"&&selectedFamily==="cherry")||(["mechanical","mediaBay","talk","stop","dictate"].includes(key)&&selectedFamily!=="cherry"))return false;
        }else return false;
        if(textGesture){if(editHistory.gesture===null)beginHistoryGesture();}else endHistoryGesture();
        const before=editHistory.snap(),next=Object.assign({},spec,{[key]:value});
        if(key==="mechanical"&&!value)stopVoicePreview();
        if(key==="mechanical"&&value){next.width=Math.max(390,next.width);next.height=Math.max(108,next.height);}
        authored=Object.assign({},authored,{[selectedFamily]:next});
        if(key==="singleLine"&&value)editText(text.replace(/\r\n|[\r\n\u0085\u2028\u2029]/g," "));
        editHistory.record(before);return true;
    }
    function editText(value){
        if(typeof value!=="string"||value.length>4096)return false;
        if(spec.singleLine&&/[\r\n\u0085\u2028\u2029]/.test(value))return false;
        if(value!==text)drafts=Object.assign({},drafts,{[selectedFamily]:value});
        return true;
    }
    function clearText(){return editText("");}
    function submit(){
        if(!text.trim().length)return false;
        localSubmissions=Object.assign({},localSubmissions,{[selectedFamily]:{count:receipt.count+1,length:text.length}});
        return true;
    }
    function resetStyle(){
        endHistoryGesture();const before=editHistory.snap();stopVoicePreview();
        const next=Object.assign({},authored);delete next[selectedFamily];authored=next;
        if(spec.singleLine)editText(text.replace(/\r\n|[\r\n\u0085\u2028\u2029]/g," "));
        editHistory.record(before);
    }
}
