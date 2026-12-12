// Read-only bounded provider snapshots; no provider data or request authority.
const keys=["attempts","exits","zeroExits","nonzeroExits","streamCallbacks","acceptedStreams","discardedStreams","handlerTimed","handlerMs","clockRejects"];
const providers=["primary","fallback","airQuality"];
const rowKeys=["hourlyRows","dailyRows","aqiRows"];
function normalize(x) {
    const count=n=>Number.isSafeInteger(n)&&n>=0;
    if(!x||typeof x.lifetime!=="string"||!x.lifetime||!x.paths||!rowKeys.every(k=>count(x[k]))
        ||typeof x.weatherLoading!=="boolean"||typeof x.aqiLoading!=="boolean")return null;
    const paths={};
    for(const id of providers){
        const a=x.paths[id];
        if(!a||!keys.every(k=>count(a[k]))||a.zeroExits+a.nonzeroExits!==a.exits
            ||a.acceptedStreams+a.discardedStreams!==a.streamCallbacks
            ||a.handlerTimed+a.clockRejects!==a.acceptedStreams||(!a.handlerTimed&&a.handlerMs!==0))return null;
        paths[id]={};
        for(const k of keys)paths[id][k]=a[k];
    }
    return {lifetime:x.lifetime,paths,hourlyRows:x.hourlyRows,dailyRows:x.dailyRows,aqiRows:x.aqiRows,weatherLoading:x.weatherLoading,aqiLoading:x.aqiLoading};
}
function compare(reference,latest) {
    const a=reference&&normalize(reference.reading),b=latest&&normalize(latest.reading);
    const elapsed=reference&&latest?latest.atMs-reference.atMs:null;
    let status="no-pair";
    if(a&&b){
        if(a.lifetime!==b.lifetime)status="lifetime-unknown-or-changed";
        else if(!Number.isSafeInteger(reference.atMs)||!Number.isSafeInteger(latest.atMs)||!Number.isSafeInteger(elapsed)||elapsed<=0)status="invalid-clock";
        else if(providers.some(id=>keys.some(k=>b.paths[id][k]<a.paths[id][k])))status="counter-reset";
        else status="observed";
    }
    const valid=status==="observed";
    const labels=["Attempts","Exit callbacks","Zero exit code","Nonzero exit code","Stream callbacks","Context accepted","Context discarded","Timed handlers","Handler elapsed","Clock rejects"];
    const titles=["PRIMARY / WTTR","FALLBACK / OPEN-METEO","AIR QUALITY / OPEN-METEO"];
    const rows=providers.map((id,i)=>{
        const x=a&&a.paths[id],y=b&&b.paths[id];
        const value=(o,k)=>o&&(k!=="handlerMs"||o.handlerTimed>0)?o[k]:null;
        return {label:titles[i],status,rate:valid?(y.attempts-x.attempts)*1000/elapsed:null,
            metrics:keys.map((k,j)=>({label:labels[j],unit:k==="handlerMs"?"ms":"",reference:value(x,k),latest:value(y,k),
                difference:valid&&(k!=="handlerMs"||y.handlerTimed>x.handlerTimed)?y[k]-x[k]:null}))};
    });
    rows.push({label:"RETAINED FORECAST RECORDS",status,rate:null,metrics:rowKeys.map((k,i)=>({
        label:["Hourly forecast","Daily forecast","Air quality forecast"][i],unit:"",reference:a?a[k]:null,latest:b?b[k]:null,difference:valid?b[k]-a[k]:null}))});
    return {status,elapsedMs:valid?elapsed:null,rows};
}
