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
    readonly property var spec:authored[selectedFamily]??defaults(selectedFamily)
    readonly property string text:drafts[selectedFamily]??""
    readonly property var receipt:localSubmissions[selectedFamily]??({count:0,length:0})
    function defaults(id){
        const compact=id==="search"||id==="message",message=id==="message";
        return {height:id==="cherry"?116:message?54:id==="search"?30:76,width:id==="cherry"?440:320,
            radius:0,borderWidth:1,focusWidth:message||id==="search"?1:2,padding:message?14:id==="search"?5:11,fontSize:message?14:id==="search"?12:16,
            fontFamily:"GohuFont 11 Nerd Font Mono",placeholder:id==="search"?"SEARCH LOCAL RECORDS":message?"MESSAGE...":id==="cherry"?"MESSAGE TO CHERRY":"ENTER PROMPT...",
            fill:String(message?Colors.dark:Colors.black),ink:String(message?Colors.white:Colors.magenta),
            idle:String(Colors.cyan),hover:String(message?Colors.cyan:Colors.orange),focus:String(message?Colors.orange:Colors.magenta),
            selection:String(message?Colors.orange:id==="search"?Colors.yellow:Colors.magenta),selectedInk:String(Colors.black),
            placeholderInk:String(message?Colors.cyan:Colors.magenta),singleLine:compact,primary:true,clear:true,select:true,enterSubmits:compact,
            microscope:id==="search",mechanical:id==="cherry",mediaBay:id==="cherry",
            bayRecess:String(Colors.forestPlastic("post-apollo-black").recess),bayRim:String(Colors.white),bayUpper:String(Colors.cyan),bayLower:String(Colors.magenta)};
    }
    function choose(id){if(!families.some(row=>row.id===id))return false;selectedFamily=id;return true;}
    function edit(key,value){
        const ranges={height:[selectedFamily==="cherry"&&spec.mechanical?108:28,190],width:[selectedFamily==="cherry"&&spec.mechanical?390:160,620],radius:[0,40],borderWidth:[0,6],focusWidth:[0,6],padding:[2,24],fontSize:[8,28]};
        if(Object.prototype.hasOwnProperty.call(ranges,key)){
            if(!Number.isInteger(value)||value<ranges[key][0]||value>ranges[key][1])return false;
        }else if(["fill","ink","idle","hover","focus","selection","selectedInk","placeholderInk"].includes(key)){
            if(typeof value!=="string"||!/^#[0-9a-fA-F]{6}$/.test(value))return false;
        }else if(["bayRecess","bayRim","bayUpper","bayLower"].includes(key)){
            if(selectedFamily!=="cherry"||typeof value!=="string"||!/^#[0-9a-fA-F]{6}$/.test(value))return false;
        }else if(key==="placeholder"){
            if(typeof value!=="string"||value.length>96||/[\r\n\u2028\u2029]/.test(value))return false;
        }else if(key==="fontFamily"){
            if(typeof value!=="string"||value.length>128||/[\r\n\u2028\u2029]/.test(value))return false;
        }else if(["singleLine","primary","clear","select","enterSubmits","microscope","mechanical","mediaBay"].includes(key)){
            if(typeof value!=="boolean"||(key==="singleLine"&&["search","message"].includes(selectedFamily))
                ||(key==="microscope"&&selectedFamily!=="search")||(["mechanical","mediaBay"].includes(key)&&selectedFamily!=="cherry"))return false;
        }else return false;
        const next=Object.assign({},spec,{[key]:value});
        if(key==="mechanical"&&value){next.width=Math.max(390,next.width);next.height=Math.max(108,next.height);}
        authored=Object.assign({},authored,{[selectedFamily]:next});
        if(key==="singleLine"&&value)editText(text.replace(/\r\n|[\r\n\u0085\u2028\u2029]/g," "));
        return true;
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
        const next=Object.assign({},authored);delete next[selectedFamily];authored=next;
        if(spec.singleLine)editText(text.replace(/\r\n|[\r\n\u0085\u2028\u2029]/g," "));
    }
}
