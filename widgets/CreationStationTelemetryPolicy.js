// Pure bounded presentation only; no telemetry owner/event/host read.
const metrics=["cpu","mem","io"];
const defaultStyle={trace:"#FF00FF",grid:"#FF00FF",fill:"#FF00FF",gridLines:3,gridOpacity:130,fillOpacity:200,lineWidth:20,glowWidth:60,glowOpacity:200,fillShape:"segment",range:25,slots:48};
const limits={gridLines:[0,12],gridOpacity:[0,1000],fillOpacity:[0,1000],lineWidth:[5,60],glowWidth:[0,120],glowOpacity:[0,1000],range:[5,100],slots:[12,96]};
function initial(){return JSON.parse(JSON.stringify(defaultStyle));}
function valid(v){return !!v&&Object.keys(v).length===Object.keys(defaultStyle).length&&Object.keys(defaultStyle).every(k=>Object.prototype.hasOwnProperty.call(v,k))
    &&["trace","grid","fill"].every(k=>typeof v[k]==="string"&&/^#[0-9A-F]{6}$/.test(v[k]))
    &&["segment","point"].includes(v.fillShape)&&Object.keys(limits).every(k=>Number.isInteger(v[k])&&v[k]>=limits[k][0]&&v[k]<=limits[k][1]);}
function edit(v,key,value){if(!valid(v)||!Object.prototype.hasOwnProperty.call(defaultStyle,key))return null;
    const next=Object.assign({},v,{[key]:["trace","grid","fill"].includes(key)&&typeof value==="string"?value.toUpperCase():value});return valid(next)?next:null;}
function trace(metric,slots,phase){
    if(!metrics.includes(metric)||!Number.isInteger(slots)||slots<12||slots>96||!Number.isInteger(phase)||phase<0||phase>9999)return [];
    const out=[];
    for(let i=0;i<slots;i++){
        const t=i+phase;
        const val=metric==="cpu"?38+18*Math.sin(t*.39)+10*Math.cos(t*.91)+(t%17===0?23:0)
            :metric==="mem"?56+10*Math.sin(t*.11)+4*Math.cos(t*.31)
            :12+8*Math.sin(t*.67)+(t%13<3?55:0);
        out.push(Math.round(Math.max(0,Math.min(100,val))*10)/10);
    }return out;
}
if(typeof module!=="undefined")module.exports={metrics,initial,valid,edit,limits,trace};
