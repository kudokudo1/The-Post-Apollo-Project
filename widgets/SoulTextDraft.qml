import QtQuick
import "SoulTextPolicy.js" as Policy
// Session authoring drafts; durable text records are owned by SoulArtboardDraft.
QtObject {
    id:root
    property var values:({"text":{text:"",size:22,width:130,height:80,align:"left",typography:Policy.typographyDefaults()},"bubble":{text:"",size:20,width:145,height:88,align:"center",typography:Policy.typographyDefaults()}})
    property var editing:({})
    readonly property var installedFamilies:["sans-serif","serif","monospace"].concat(Qt.fontFamilies().filter(v=>Policy.validFamily(v)&&!["sans-serif","serif","monospace"].includes(v)).sort())
    property string recipeNotice:""
    property FontMetrics pointMetrics:FontMetrics{}
    function typographyFor(kind){return fields(kind)?.typography??Policy.typographyDefaults();}
    function fontOptions(kind){const name=typographyFor(kind).family;return installedFamilies.includes(name)?installedFamilies:[name].concat(installedFamilies);}
    function missingFont(kind){return !installedFamilies.includes(typographyFor(kind).family);}
    function trackingSupported(kind){return Policy.trackable(fields(kind)?.text??"");}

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
        else if(key==="size"){if(!Number.isInteger(value)||value<8||value>1000)return false;}
        else if(["width","height"].includes(key)){if(!Number.isInteger(value)||value<24||value>8192)return false;}
        else if(["family","bold","italic","tracking","lineHeight","layout"].includes(key)){
            const t=Object.assign({},typographyFor(kind));t[key]=value;
            if(!Policy.validTypography(t,key==="tracking"?fields(kind).text:"",kind))return false;
            const next=clone(values);next[kind].typography=t;values=next;return true;
        }else return false;
        const next=clone(values);next[kind][key]=value;values=next;return true;
    }
    function beginEdit(boardId,layerId,mark){
        if(!fields(mark?.tool))return false;
        const next=clone(values);next[mark.tool]={text:mark.text,size:mark.size,width:mark.width,height:mark.height,align:mark.align,typography:clone(mark.typography??Policy.typographyDefaults())};values=next;
        const edit=clone(editing);edit[mark.tool]={boardId:boardId,layerId:layerId,id:mark.id,expected:clone(mark)};editing=edit;setRecolor(mark.tool,false);return true;
    }
    function clearEdit(kind){const edit=clone(editing);delete edit[kind];editing=edit;}
    function recipe(kind,inks,opacity){
        const original=fields(kind);recipeNotice="";
        if(!original||!original.text.trim()||!inks||!inks[0]||!inks[1])return null;
        const v=clone(original),t=typographyFor(kind);
        if(!Policy.validTypography(t,v.text,kind)){recipeNotice="TRACKING REQUIRES LATIN TEXT // SET TRACKING TO 0";return null;}
        if(t.tracking < -Math.floor(v.size/3)){recipeNotice="TRACKING TOO TIGHT FOR FONT SIZE";return null;}
        if(t.layout==="point"){
            pointMetrics.font=Qt.font({family:t.family,pixelSize:v.size,bold:t.bold,italic:t.italic});
            const lines=v.text.split("\n"),width=Math.max(...lines.map(line=>pointMetrics.advanceWidth(line)+Math.max(0,Array.from(line).length-1)*t.tracking));
            v.width=Math.max(24,Math.ceil(width+4+v.size*(t.italic?.25:.08)));
            v.height=Math.max(24,Math.ceil((lines.length-1)*v.size*t.lineHeight/100+pointMetrics.height+4));
            if(v.width>8192||v.height>8192){recipeNotice="POINT TEXT EXTENT LIMIT // REDUCE SIZE OR USE PARAGRAPH";return null;}
        }
        if(JSON.stringify(t)===JSON.stringify(Policy.typographyDefaults())&&v.size<=200&&v.width<=2048&&v.height<=2048)delete v.typography;else v.typography=clone(t);
        // Text uses front ink; the Bubble background uses the other ink.
        const existing=context(kind)?.expected;if(existing&&!recolor(kind))return Object.assign({},v,{tool:kind,ink:clone(existing.ink),fill:clone(existing.fill),opacity:opacity});
        return Object.assign({},v,{tool:kind,ink:clone(inks[0]),fill:kind==="bubble"?clone(inks[1]):null,opacity:opacity});
    }
}
