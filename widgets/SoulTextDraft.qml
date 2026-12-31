import QtQuick
import "SoulTextPolicy.js" as Policy
// Session authoring drafts; durable text records are owned by SoulArtboardDraft.
QtObject {
    id:root
    property var values:({"text":{text:"",size:22,width:130,height:80,align:"left"},"bubble":{text:"",size:20,width:145,height:88,align:"center"}})
    property var editing:({})
    property bool inlineActive:false
    property var recolors:({})
    function recolor(kind){return recolors[kind]===true;}
    function setRecolor(kind,value){if(!fields(kind)||typeof value!=="boolean")return false;const next=clone(recolors);next[kind]=value;recolors=next;return true;}
    function clone(v){return JSON.parse(JSON.stringify(v));}
    function fields(kind){return values[kind]??null;}
    function context(kind){return editing[kind]??null;}
    function validText(value){return Policy.validText(value);}
    function setField(kind,key,value){
        if(!fields(kind))return false;
        if(key==="text"){if(!validText(value))return false;}
        else if(key==="align"){if(!["left","center","right"].includes(value))return false;}
        else if(key==="size"){if(!Number.isInteger(value)||value<8||value>200)return false;}
        else if(["width","height"].includes(key)){if(!Number.isInteger(value)||value<24||value>2048)return false;}
        else return false;
        const next=clone(values);next[kind][key]=value;values=next;return true;
    }
    function beginEdit(boardId,layerId,mark){
        if(!fields(mark?.tool))return false;
        const next=clone(values);next[mark.tool]={text:mark.text,size:mark.size,width:mark.width,height:mark.height,align:mark.align};values=next;
        const edit=clone(editing);edit[mark.tool]={boardId:boardId,layerId:layerId,id:mark.id,expected:clone(mark)};editing=edit;setRecolor(mark.tool,false);return true;
    }
    function clearEdit(kind){const edit=clone(editing);delete edit[kind];editing=edit;}
    function recipe(kind,inks,opacity){
        const v=fields(kind);if(!v||!v.text.trim()||!inks||!inks[0]||!inks[1])return null;
        // Text uses front ink; the Bubble background uses the other ink.
        const existing=context(kind)?.expected;if(existing&&!recolor(kind))return Object.assign({},v,{tool:kind,ink:clone(existing.ink),fill:clone(existing.fill),opacity:opacity});
        return Object.assign({},v,{tool:kind,ink:clone(inks[0]),fill:kind==="bubble"?clone(inks[1]):null,opacity:opacity});
    }
}
