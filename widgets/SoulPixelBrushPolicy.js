.pragma library

// Board coordinates are integer pixel edges, independent of camera/rotation.
// A stroke is a union of square cells; every traversal is deterministic.
var MAX_CELLS=32768;
var MAX_SOFT_CELLS=8192;
function snap(x,y,w,h){
    if(!Number.isFinite(x)||!Number.isFinite(y)||!Number.isInteger(w)||!Number.isInteger(h)||w<1||h<1)return null;
    return [Math.max(0,Math.min(w-1,Math.floor(x))),Math.max(0,Math.min(h-1,Math.floor(y)))];
}
function count(points){
    if(!Array.isArray(points)||!points.length)return Infinity;
    var n=1;for(var i=0;i<points.length;i++){var p=points[i];if(!Array.isArray(p)||p.length!==2||!p.every(Number.isInteger))return Infinity;
        if(i)n+=Math.max(Math.abs(p[0]-points[i-1][0]),Math.abs(p[1]-points[i-1][1]));if(n>MAX_CELLS)return n;}
    return n;
}
function cells(points){
    if(count(points)>MAX_CELLS)return null;
    var out=[],seen={};
    function add(x,y){var k=x+":"+y;if(!seen[k]){seen[k]=true;out.push([x,y]);}}
    add(points[0][0],points[0][1]);
    for(var i=1;i<points.length;i++){
        var a=points[i-1],b=points[i],x=a[0],y=a[1],dx=Math.abs(b[0]-x),sx=x<b[0]?1:-1,dy=-Math.abs(b[1]-y),sy=y<b[1]?1:-1,err=dx+dy;
        while(x!==b[0]||y!==b[1]){var e=2*err;if(e>=dy){err+=dy;x+=sx;}if(e<=dx){err+=dx;y+=sy;}add(x,y);}
    }
    return out;
}
function square(x,y,size){if(!Number.isInteger(x)||!Number.isInteger(y)||!Number.isInteger(size)||size<1||size>3)return null;var half=Math.floor((size-1)/2);return {x:x-half,y:y-half,w:size,h:size};}

function runs(points,size){
    var c=cells(points);if(!c||!Number.isInteger(size)||size<1||size>3)return null;
    var rows={};
    for(var p of c){var q=square(p[0],p[1],size);for(var y=q.y;y<q.y+q.h;y++){var r=rows[y]??[];r.push([q.x,q.x+q.w]);rows[y]=r;}}
    var out=[];for(var y of Object.keys(rows).map(Number).sort((a,b)=>a-b)){var row=rows[y].sort((a,b)=>a[0]-b[0]),start=row[0][0],end=row[0][1];
        for(var i=1;i<row.length;i++){if(row[i][0]<=end)end=Math.max(end,row[i][1]);else{out.push({x:start,y:y,w:end-start});start=row[i][0];end=row[i][1];}}out.push({x:start,y:y,w:end-start});}
    return out;
}

// Optional one-cell soft fringe. All cells are still integer-aligned and
// nonoverlapping; the original square core remains fully covered. The
// fringe is a union, not accumulated per pointer sample or stamp.
function mergeIntervals(row){
    if(!row.length)return [];
    const sorted=row.slice().sort((a,b)=>a[0]-b[0]),out=[];let lo=sorted[0][0],hi=sorted[0][1];
    for(let i=1;i<sorted.length;i++){let q=sorted[i];if(q[0]<=hi)hi=Math.max(hi,q[1]);else{out.push([lo,hi]);lo=q[0];hi=q[1];}}
    out.push([lo,hi]);return out;
}
function subtractIntervals(row,blocked){
    const out=[];let j=0;
    for(const q of row){let x=q[0],end=q[1];while(j<blocked.length&&blocked[j][1]<=x)j++;let k=j;
        while(k<blocked.length&&blocked[k][0]<end){const cut=blocked[k];if(cut[0]>x)out.push([x,Math.min(end,cut[0])]);x=Math.max(x,cut[1]);if(x>=end)break;k++;}
        if(x<end)out.push([x,end]);}
    return out;
}
function softRuns(points,size){
    if(count(points)>MAX_SOFT_CELLS)return null;
    const core=runs(points,size);if(!core)return null;
    const rows={},ys=new Set(),out=[];
    for(const q of core){(rows[q.y]??(rows[q.y]=[])).push([q.x,q.x+q.w]);ys.add(q.y-1);ys.add(q.y);ys.add(q.y+1);}
    for(const y of Array.from(ys).sort((a,b)=>a-b)){
        const row=rows[y]??[],near=(rows[y-1]??[]).concat(rows[y+1]??[]);
        const orth=mergeIntervals(row.map(q=>[q[0]-1,q[1]+1]).concat(near));
        const quarter=subtractIntervals(orth,row);
        const diagonal=subtractIntervals(mergeIntervals(near.map(q=>[q[0]-1,q[1]+1])),orth);
        for(const q of row)out.push({x:q[0],y:y,w:q[1]-q[0],alpha:255});
        for(const q of quarter)out.push({x:q[0],y:y,w:q[1]-q[0],alpha:64});
        for(const q of diagonal)out.push({x:q[0],y:y,w:q[1]-q[0],alpha:32});
    }
    return out;
}
