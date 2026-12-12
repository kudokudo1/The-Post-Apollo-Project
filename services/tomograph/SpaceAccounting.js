const keys=["attempts","exits","zeroExits","nonzeroExits","streamCallbacks","handlerTimed","handlerMs","clockRejects"];
const providers=["kp","solarWind","magneticField","solarFlux"];
function normalize(x) {
    const count=n=>Number.isSafeInteger(n)&&n>=0;
    if(!x||typeof x.lifetime!=="string"||!x.lifetime||!x.paths||!count(x.kpRows))return null;
    const paths={};
    for(const id of providers){
        const a=x.paths[id];
        if(!a||!keys.every(k=>count(a[k]))||a.zeroExits+a.nonzeroExits!==a.exits
            ||a.handlerTimed+a.clockRejects!==a.streamCallbacks||(!a.handlerTimed&&a.handlerMs!==0))return null;
        paths[id]={};for(const k of keys)paths[id][k]=a[k];
    }
    return {lifetime:x.lifetime,paths,kpRows:x.kpRows};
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
    const labels=["Attempts","Exit callbacks","Zero exit code","Nonzero exit code","Stream callbacks","Timed handlers","Handler elapsed","Clock rejects"];
    const titles=["GEOMAGNETIC KP","SOLAR WIND","MAGNETIC FIELD","SOLAR RADIO FLUX"];
    const rows=providers.map((id,i)=>{
        const x=a&&a.paths[id],y=b&&b.paths[id];
        const value=(o,k)=>o&&(k!=="handlerMs"||o.handlerTimed>0)?o[k]:null;
        return {label:titles[i],status,rate:valid?(y.attempts-x.attempts)*1000/elapsed:null,metrics:keys.map((k,j)=>({label:labels[j],unit:k==="handlerMs"?"ms":"",reference:value(x,k),latest:value(y,k),difference:valid&&(k!=="handlerMs"||y.handlerTimed>x.handlerTimed)?y[k]-x[k]:null}))};
    });
    rows.push({label:"RETAINED KP RECORDS",status,rate:null,metrics:[{label:"Kp history rows",unit:"",reference:a?a.kpRows:null,latest:b?b.kpRows:null,difference:valid?b.kpRows-a.kpRows:null}]});
    return {status,elapsedMs:valid?elapsed:null,rows};
}
