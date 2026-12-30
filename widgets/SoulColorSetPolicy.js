.pragma library

var MAX_SETS=64
var MAX_COLORS=256
var MAX_BYTES=524288
function initial(){
    return {version:1,nextId:4,sets:[1,2,3].map(function(i){return {id:"set-"+i,name:"Color Set "+i,colors:[]}})}
}
function validName(name){return typeof name==="string"&&name.trim()===name&&name.length>=1&&name.length<=48&&!/[\x00-\x1f\x7f]/.test(name)}
function color(hex,alpha){
    if(typeof hex!=="string"||!/^#[0-9a-fA-F]{6}$/.test(hex)||![0,255].includes(alpha))return null
    return {hex:alpha===0?"#000000":hex.toUpperCase(),alpha:alpha}
}
function validColors(colors){
    if(!Array.isArray(colors)||colors.length>MAX_COLORS)return false
    var keys=[]
    for(var i=0;i<colors.length;i++){
        var c=colors[i],v=c&&color(c.hex,c.alpha)
        if(!v||Object.keys(c).length!==2||v.hex!==c.hex)return false
        var k=v.hex+":"+v.alpha;if(keys.includes(k))return false;keys.push(k)
    }
    return true
}
function normalize(record){
    if(!record||Object.keys(record).length!==3||record.version!==1||!Number.isInteger(record.nextId)||record.nextId<1||record.nextId>1000000000||
        !Array.isArray(record.sets)||!record.sets.length||record.sets.length>MAX_SETS)return null
    var names=[],ids=[]
    for(var i=0;i<record.sets.length;i++){
        var s=record.sets[i]
        if(!s||Object.keys(s).length!==3||typeof s.id!=="string"||!/^set-[1-9][0-9]{0,8}$/.test(s.id)||Number(s.id.slice(4))>=record.nextId||
            !validName(s.name)||!validColors(s.colors)||ids.includes(s.id)||names.includes(s.name.toLowerCase()))return null
        names.push(s.name.toLowerCase());ids.push(s.id)
    }
    return JSON.parse(JSON.stringify(record))
}
function encode(record){var r=normalize(record);if(!r)return null;var t=JSON.stringify(r);return t.length<=MAX_BYTES?t:null}
function decode(text){if(typeof text!=="string"||text.length>MAX_BYTES)return null;try{return normalize(JSON.parse(text))}catch(e){return null}}
function save(record,id,name,colors){
    var copy=normalize(record),title=typeof name==="string"?name.trim():""
    if(!copy||!validName(title)||!validColors(colors))return null
    if(copy.sets.some(function(s){return s.id!==id&&s.name.toLowerCase()===title.toLowerCase()}))return null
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
