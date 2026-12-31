.pragma library
// Only the canonical CPU++ system observation receipt qualifies. No parsing
// arbitrary visible message text and no live telemetry read by historical UI.
function pct(v){return typeof v==="number"&&isFinite(v)&&v>=0&&v<=100?v:null;}
function count(v){return Number.isSafeInteger(v)&&v>=0?v:null;}
function describe(sourceId,category,context,metrics){
    if(sourceId!=="cpu-plus-system"||category!=="internal"||
        context?.eventType!=="system-observation-report"||!metrics||typeof metrics!=="object")return null;
    const keys=["cpuPercent","memoryPercent","swapPercent","gpuPercent","rootStoragePercent","networkUp","networkDown","networkUnknown"];
    if(!keys.some(k=>Object.prototype.hasOwnProperty.call(metrics,k)))return null;
    const rows=[
        {category:"CPU",label:"CPU",value:pct(metrics.cpuPercent)},
        {category:"MEMORY",label:"RAM",value:pct(metrics.memoryPercent)},
        {category:"SWAP",label:"SWAP",value:pct(metrics.swapPercent)},
        {category:"GPU",label:"GPU",value:pct(metrics.gpuPercent)},
        {category:"STORAGE",label:"ROOT STORAGE",value:pct(metrics.rootStoragePercent)}
    ];
    const counts=[count(metrics.networkUp),count(metrics.networkDown),count(metrics.networkUnknown)];
    const network=counts.every(v=>v!==null)&&counts.some(v=>v>0)?counts:null;
    return {kind:"system",rows,network,observedAt:typeof context.observedAtUtc==="string"?context.observedAtUtc:""};
}
// Exact compact deck uses 3 rows of 59 + 2 spaces of 4 + time 15 + 4 gap.
function popupExtraHeight(snapshot){return snapshot?204:0;}
