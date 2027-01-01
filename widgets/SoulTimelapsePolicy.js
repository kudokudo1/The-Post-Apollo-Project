.pragma library
.import "SoulFolderPolicy.js" as Folders
.import "SoulLayerStylePolicy.js" as Style
.import "SoulAdjustmentPolicy.js" as Adjustment

// Artwork-only local edit checkpoints, not desktop capture. The mark pool
// deduplicates immutable drawing records; frame references preserve actual
// paint order and isolated group composition. No camera, guide, UI or audio.
var MAX_FRAMES=512
var MAX_BYTES=128000
var MAX_MARKS=2048
function clone(v){return JSON.parse(JSON.stringify(v))}
function stable(v){if(v===null||typeof v!=="object")return JSON.stringify(v);if(Array.isArray(v))return "["+v.map(stable).join(",")+"]";return "{"+Object.keys(v).sort().map(k=>JSON.stringify(k)+":"+stable(v[k])).join(",")+"}"}
function utf8(s){var n=0;for(var i=0;i<s.length;i++){var c=s.charCodeAt(i);if(c<128)n++;else if(c<2048)n+=2;else if(c>=0xd800&&c<=0xdbff&&i+1<s.length&&s.charCodeAt(i+1)>=0xdc00&&s.charCodeAt(i+1)<=0xdfff){n+=4;i++;}else n+=3;}return n}
function start(){return {version:1,enabled:true,paused:false,marks:[],frames:[]}}
function state(t){return !t?.enabled?"off":t.paused?"paused-limit":"recording"}
function capture(board,record,single=false){
    if(!record?.enabled||record.paused)return record;
    var marks=record.marks.slice(),lookup={},layers=[],needed={},folders=[];
    for(var i=0;i<marks.length;i++)lookup[stable(marks[i])]=i;
    for(var layer of Folders.renderOrder(board)){
        if(!Folders.visible(board,layer)||layer.opacity===0||!layer.content.length&&!Adjustment.isLayer(layer))continue;
        const clip=Folders.resolvedClip(board,layer),base=clip?(board.layers??[]).find(v=>v.id===clip):null,group=clip?.startsWith("folder-")?Folders.folderScope(board,clip):null;
        if(layer.clipBaseId&&!(group?group.layers.some(v=>Folders.visible(board,v)&&v.opacity>0&&v.content.length&&(Folders.ancestors(board,v)??[]).every(f=>f.opacity!==0)):base&&Folders.visible(board,base)&&base.opacity>0&&base.content.length))continue;
        var path=Folders.ancestors(board,layer);if(!path||path.some(f=>f.opacity===0))continue;
        for(var f of path)needed[f.id]=true;
        var refs=[];
        for(var mark of layer.content){
            var key=stable(mark),ref=lookup[key];if(ref===undefined){if(marks.length>=(single?4096:MAX_MARKS))return Object.assign({},record,{paused:true});ref=marks.length;lookup[key]=ref;marks.push(clone(mark));}
            refs.push(ref);
        }
        const entry={id:layer.id,opacity:layer.opacity,blendMode:layer.blendMode??"normal",folderId:layer.folderId??"",refs:refs};if(clip)entry.clipBaseId=clip;if(Object.prototype.hasOwnProperty.call(layer,"fill"))entry.fill=layer.fill;if(layer.draftLayer===true)entry.draftLayer=true;if(layer.content.some(m=>m.kind==="rgba-tiled"))entry.storageType="raster";if(["file-object","fill-layer"].includes(layer.storageType))entry.storageType=layer.storageType;if(Adjustment.isLayer(layer)){entry.storageType="adjustment";entry.adjustment=clone(layer.adjustment);}if(Style.active(layer.layerStyle))entry.layerStyle=clone(layer.layerStyle);if(["coverage8","coverage1","halftone"].includes(layer.storageType)){entry.storageType=layer.storageType;entry.coverageTint=layer.coverageTint;if(layer.storageType==="halftone")entry.halftoneRecipe=clone(layer.halftoneRecipe);}
        if(layer.mask?.enabled&&(layer.mask.version===2||layer.mask.content.length)){if(layer.mask.version===2)entry.maskBasis={base:layer.mask.base,region:clone(layer.mask.region)};const maskRefs=[];for(const mark of layer.mask.content){var key=stable(mark),ref=lookup[key];if(ref===undefined){if(marks.length>=(single?4096:MAX_MARKS))return Object.assign({},record,{paused:true});ref=marks.length;lookup[key]=ref;marks.push(clone(mark));}maskRefs.push(ref);}entry.maskRefs=maskRefs;}
        layers.push(entry);
    }
    for(var f of board.layerFolders??[])if(needed[f.id]){
        const entry={id:f.id,parentId:f.parentId??"",opacity:f.opacity??100,blendMode:f.blendMode??"normal"};
        if(f.mask?.enabled&&(f.mask.version===2||f.mask.content.length)){if(f.mask.version===2)entry.maskBasis={base:f.mask.base,region:clone(f.mask.region)};const refs=[];for(const mark of f.mask.content){var key=stable(mark),ref=lookup[key];if(ref===undefined){if(marks.length>=(single?4096:MAX_MARKS))return Object.assign({},record,{paused:true});ref=marks.length;lookup[key]=ref;marks.push(clone(mark));}refs.push(ref);}entry.maskRefs=refs;}
        folders.push(entry);
    }
    var frame={width:board.width??board.size,height:board.height??board.size,paperColor:board.metadata?.paperColor??null,layers:layers,folders:folders};
    var previous=record.frames[record.frames.length-1];
    if(previous&&stable(previous)===stable(frame))return record;
    if(!single&&record.frames.length>=MAX_FRAMES)return Object.assign({},record,{paused:true});
    var next=Object.assign({},record,{marks:marks,frames:record.frames.concat([frame])});
    if(utf8(JSON.stringify(next))>(single?2*1024*1024:MAX_BYTES))return Object.assign({},record,{paused:true});
    return next;
}
function materialize(record,index,assets={}){
    if(!record||!Number.isInteger(index)||index<0||index>=record.frames.length)return null;
    var f=record.frames[index],layers=[];
    for(var l of f.layers){var content=[];for(var ref of l.refs){if(!record.marks[ref])return null;content.push(clone(record.marks[ref]));}
        var value={id:l.id,name:"Layer",visible:true,opacity:l.opacity,blendMode:l.blendMode,content:content};if(l.folderId)value.folderId=l.folderId;if(Object.prototype.hasOwnProperty.call(l,"fill"))value.fill=l.fill;if(l.draftLayer===true)value.draftLayer=true;if(l.storageType==="raster")value.storageType="raster";if(["file-object","fill-layer"].includes(l.storageType))value.storageType=l.storageType;if(l.storageType==="adjustment"){value.storageType="adjustment";value.adjustment=clone(l.adjustment);}if(["coverage8","coverage1","halftone"].includes(l.storageType)){value.storageType=l.storageType;value.coverageTint=l.coverageTint;if(l.storageType==="halftone")value.halftoneRecipe=clone(l.halftoneRecipe);}if(l.clipBaseId)value.clipBaseId=l.clipBaseId;if(l.layerStyle)value.layerStyle=clone(l.layerStyle);if(l.maskRefs){const mask=[];for(const ref of l.maskRefs){if(!record.marks[ref])return null;mask.push(clone(record.marks[ref]));}value.mask=l.maskBasis?{version:2,enabled:true,base:l.maskBasis.base,region:clone(l.maskBasis.region),content:mask}:{version:1,enabled:true,content:mask};}layers.push(value);}
    const folders=[];for(const v of f.folders){const value={id:v.id,parentId:v.parentId,name:"Folder",collapsed:false,visible:true,opacity:v.opacity,blendMode:v.blendMode};if(v.maskRefs){const mask=[];for(const ref of v.maskRefs){if(!record.marks[ref])return null;mask.push(clone(record.marks[ref]));}value.mask=v.maskBasis?{version:2,enabled:true,base:v.maskBasis.base,region:clone(v.maskBasis.region),content:mask}:{version:1,enabled:true,content:mask};}folders.push(value);}
    return {id:"timelapse-frame-"+index,width:f.width,height:f.height,metadata:{paperColor:f.paperColor},layers:layers,layerFolders:folders,assetSources:assets};
}

function diskStart(){return {version:2,enabled:true,paused:false,sessionId:"",frameCount:0,headSha256:"0".repeat(64)}}
function count(record){return record?.version===2?record.frameCount:record?.frames?.length??0}
function checkpoint(board){const value=capture(board,start(),true);return !value.paused&&value.frames.length===1?value:null}
