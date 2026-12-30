.pragma library

var MAX_SETS=64
var MAX_COLORS=256
var MAX_BYTES=2097152
function initial(){
    return {version:2,nextId:4,nextColorId:1,sets:[1,2,3].map(function(i){return {id:"set-"+i,name:"Color Set "+i,colors:[]}})}
}
function validName(name){return typeof name==="string"&&name.trim()===name&&name.length>=1&&name.length<=48&&!/[\x00-\x1f\x7f]/.test(name)}
function color(hex,alpha){
    if(typeof hex!=="string"||!/^#[0-9a-fA-F]{6}$/.test(hex)||![0,255].includes(alpha))return null
    return {hex:alpha===0?"#000000":hex.toUpperCase(),alpha:alpha}
}
function validSerial(n){return Number.isInteger(n)&&n>=1&&n<=1000000000}
function validColors(colors,legacy=false){
    if(!Array.isArray(colors)||colors.length>MAX_COLORS)return false
    var keys=[],ids=[]
    for(var i=0;i<colors.length;i++){
        var c=colors[i],v=c&&color(c.hex,c.alpha)
        if(!v||Object.keys(c).length!==(legacy?2:4)||v.hex!==c.hex)return false
        if(!legacy){
            if(typeof c.id!=="string"||!/^ink-[1-9][0-9]{0,8}$/.test(c.id)||!validName(c.name)||ids.includes(c.id))return false
            ids.push(c.id)
        }
        var k=v.hex+":"+v.alpha;if(keys.includes(k))return false;keys.push(k)
    }
    return true
}
function normalize(record){
    if(!record||![1,2].includes(record.version))return null
    var legacy=record.version===1
    if(Object.keys(record).length!==(legacy?3:4)||!validSerial(record.nextId)||!legacy&&!validSerial(record.nextColorId)||
        !Array.isArray(record.sets)||!record.sets.length||record.sets.length>MAX_SETS)return null
    var names=[],ids=[],colorIds=[]
    for(var i=0;i<record.sets.length;i++){
        var s=record.sets[i]
        if(!s||Object.keys(s).length!==3||typeof s.id!=="string"||!/^set-[1-9][0-9]{0,8}$/.test(s.id)||Number(s.id.slice(4))>=record.nextId||
            !validName(s.name)||!validColors(s.colors,legacy)||ids.includes(s.id)||names.includes(s.name.toLowerCase()))return null
        names.push(s.name.toLowerCase());ids.push(s.id)
        if(!legacy)for(var j=0;j<s.colors.length;j++){
            var c=s.colors[j];if(colorIds.includes(c.id)||Number(c.id.slice(4))>=record.nextColorId)return null;colorIds.push(c.id)
        }
    }
    var copy=JSON.parse(JSON.stringify(record))
    // Preserve exact v1 ordering and RGBA; deterministically give each old
    // swatch an identity and a default display label. No write until Save.
    if(legacy){
        copy.version=2;copy.nextColorId=1
        for(var i=0;i<copy.sets.length;i++)copy.sets[i].colors=copy.sets[i].colors.map(function(c){
            return {id:"ink-"+copy.nextColorId++,name:c.alpha===0?"Transparent":c.hex,hex:c.hex,alpha:c.alpha}
        })
    }
    return copy
}
function encode(record){var r=normalize(record);if(!r)return null;var t=JSON.stringify(r);return t.length<=MAX_BYTES?t:null}
function decode(text){if(typeof text!=="string"||text.length>MAX_BYTES)return null;try{return normalize(JSON.parse(text))}catch(e){return null}}
function save(record,id,name,colors,nextColorId){
    var copy=normalize(record),title=typeof name==="string"?name.trim():""
    if(!copy||!validName(title)||!validColors(colors)||!validSerial(nextColorId)||nextColorId<copy.nextColorId)return null
    if(copy.sets.some(function(s){return s.id!==id&&s.name.toLowerCase()===title.toLowerCase()}))return null
    copy.nextColorId=nextColorId
    if(id===""){
        if(copy.sets.length>=MAX_SETS||copy.nextId>=1000000000)return null
        id="set-"+copy.nextId++;copy.sets.push({id:id,name:title,colors:JSON.parse(JSON.stringify(colors))})
    }else{
        var index=copy.sets.findIndex(function(s){return s.id===id})
        if(index<0)return null
        copy.sets[index]={id:id,name:title,colors:JSON.parse(JSON.stringify(colors))}
    }
    return normalize(copy)?{record:copy,id:id}:null
}
