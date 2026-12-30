.pragma library
// Exact typed numeric grammar; matches vector_contour_contract.py. No
// caller-supplied QML, raw SVG path strings, assets, or executable values.
var grid=1000000
var maxCommands=128
var maxTotalCommands=256
var arity={M:2,L:2,Q:4,C:6,A:6,Z:0}
function keys(v,k){return v&&typeof v==="object"&&!Array.isArray(v)&&Object.keys(v).sort().join(",")===k.slice().sort().join(",");}
function range(v,lo,hi){return Number.isInteger(v)&&v>=lo&&v<=hi;}
function valid(v){
    const drawing=keys(v,["version","commands","fillRule","color","opacity","sourceKind","strokeWidth"]);
    const imported=keys(v,["version","commands","fillRule","color","opacity","sourceSha256","sourcePart"]);
    const stroke=drawing&&v.strokeWidth>0;
    if((!drawing&&!imported)||v.version!==(drawing?2:1)||!["evenodd","nonzero"].includes(v.fillRule)
        ||typeof v.color!=="string"||!/^#[0-9a-fA-F]{6}$/.test(v.color)
        ||!range(v.opacity,1,1000)||(drawing&&(v.sourceKind!=="draw"||!range(v.strokeWidth,0,40)))
        ||(imported&&(typeof v.sourceSha256!=="string"||!/^[0-9a-f]{64}$/.test(v.sourceSha256)||!range(v.sourcePart,1,6)))
        ||!Array.isArray(v.commands)||!range(v.commands.length,stroke?2:3,maxCommands))return false;
    let opened=false,draws=0;
    for(const row of v.commands){
        if(!Array.isArray(row)||typeof row[0]!=="string"||!Object.prototype.hasOwnProperty.call(arity,row[0])
            ||row.length!==arity[row[0]]+1||!row.slice(1).every(n=>range(n,0,grid)))return false;
        const op=row[0];
        if(op==="M"){if(opened||(stroke&&row!==v.commands[0]))return false;opened=true;draws=0;}
        else if(op==="Z"){if(stroke||!opened||!draws)return false;opened=false;}
        else{
            if(!opened)return false;
            if(op==="A"&&(!row[1]||!row[2]||![0,1].includes(row[3])||![0,1].includes(row[4])))return false;
            draws++;
        }
    }
    return stroke?opened&&draws>0:!opened;
}
function path(v){
    if(!valid(v))return "";
    const scale=n=>String(n/1000);
    return v.commands.map(row=>row[0]==="A"
        ?"A "+scale(row[1])+" "+scale(row[2])+" 0 "+row[3]+" "+row[4]+" "+scale(row[5])+" "+scale(row[6])
        :row[0]+(row.length>1?" "+row.slice(1).map(scale).join(" "):"")).join(" ");
}
