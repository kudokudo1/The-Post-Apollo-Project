.pragma library
function isLayer(l){return l?.storageType==="file-object";}
function validImage(m){return m?.kind==="image"&&!m.cmyk&&["height,kind,sha256,width","height,kind,object,sha256,width"].includes(Object.keys(m).sort().join(","))&&/^[a-f0-9]{64}$/.test(m.sha256)&&Number.isInteger(m.width)&&Number.isInteger(m.height)&&m.width>=1&&m.height>=1&&m.width<=8192&&m.height<=8192&&m.width*m.height<=16000000;}
function validObject(o){
    return !!o&&Object.keys(o).sort().join(",")==="height,revision,version,width,x,y"&&o.version===1&&Number.isInteger(o.revision)&&o.revision>=1&&o.revision<=1000000000&&
        [o.x,o.y,o.width,o.height].every(Number.isInteger)&&o.x>=0&&o.y>=0&&o.width>=1&&o.height>=1&&o.x+o.width<=1000000&&o.y+o.height<=1000000;
}
function validBoard(layers){
    return Array.isArray(layers)&&layers.every(l=>isLayer(l)?Array.isArray(l.content)&&l.content.length===1&&validImage(l.content[0])&&validObject(l.content[0].object)&&!l.protectAlpha&&!l.linkGroupId:
        !(l.content??[]).some(m=>m.kind==="image"&&"object" in m));
}
function initial(record,w,h){
    if(!validImage(record)||!Number.isInteger(w)||!Number.isInteger(h)||w<1||h<1)return null;
    const k=Math.min(1,w/record.width,h/record.height),ow=Math.max(1,Math.round(record.width*k)),oh=Math.max(1,Math.round(record.height*k));
    return Object.assign({},record,{object:{version:1,revision:1,x:Math.floor((w-ow)/2),y:Math.floor((h-oh)/2),width:ow,height:oh}});
}
function replaceSource(record,previous){
    if(!validImage(record)||!validObject(previous?.object)||previous.object.revision>=1000000000)return null;
    if(record.sha256===previous.sha256)return previous;
    return Object.assign({},record,{object:Object.assign({},previous.object,{revision:previous.object.revision+1})});
}
function drag(mark,kind,dx,dy,w,h){
    if(!validImage(mark)||!validObject(mark.object)||![dx,dy,w,h].every(Number.isFinite))return null;
    const v=Object.assign({},mark.object);dx=Math.round(dx);dy=Math.round(dy);
    if(kind==="move"){
        v.x=Math.max(0,Math.min(w-v.width,v.x+dx));v.y=Math.max(0,Math.min(h-v.height,v.y+dy));
    }else if(kind==="size"){
        v.width=Math.max(1,Math.min(w-v.x,v.width+dx));v.height=Math.max(1,Math.min(h-v.y,v.height+dy));
    }else return null;
    return validObject(v)?v:null;
}
