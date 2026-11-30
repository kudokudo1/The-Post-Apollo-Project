.pragma library

// Presentation only: no body, preview, filesystem, or mutation authority.
// Bound the projection to the existing notebook contract.
var MAX_NODES = 100;
var MAX_EDGES_PER_NODE = 32;
var SPACING = 78;
var MARGIN = 44;
function project(items,partial) {
    var empty={nodes:[],edges:[],size:2*MARGIN};
    if (!Array.isArray(items) || items.length>MAX_NODES) return empty;
    var rows=[], seen=Object.create(null);
    for (var i=0;i<items.length;i++) {
        var item=items[i];
        if (!item || typeof item.id!=="string" || !/^n[1-9][0-9]{0,9}$/.test(item.id) ||
                Number(item.id.slice(1))>1000000000 || seen[item.id] ||
                typeof item.title!=="string" || item.title.length>120 ||
                !Array.isArray(item.links) || item.links.length>MAX_EDGES_PER_NODE) return empty;
        seen[item.id]=true;
        rows.push(item);
    }
    rows.sort(function(a,b){return Number(a.id.slice(1))-Number(b.id.slice(1));});
    var nodes=[], byId=Object.create(null), edges=[], omitted=0;
    var ring=0, used=0, slot=0;
    rows.forEach(function(item,index){
        if (index===0) {ring=0;slot=0;}
        else {
            if (ring===0 || used===ring*6) {ring++;used=0;}
            slot=used++;
        }
        var angle=ring===0?0:-Math.PI/2+2*Math.PI*slot/(ring*6);
        var n={id:item.id,title:item.title,points:item.favorite===true?5:4,
            x:SPACING*ring*Math.cos(angle),y:SPACING*ring*Math.sin(angle)};
        byId[n.id]=n; nodes.push(n);
    });
    var size=2*(ring*SPACING+MARGIN);
    nodes.forEach(function(n){n.x+=size/2;n.y+=size/2;});
    for (var j=0;j<rows.length;j++) {
        var source=rows[j], emitted=Object.create(null);
        for (var k=0;k<source.links.length;k++) {
            var target=source.links[k];
            if (typeof target!=="string" || !/^n[1-9][0-9]{0,9}$/.test(target) || target===source.id || emitted[target]) return empty;
            emitted[target]=true;
            if (!byId[target]) {if (partial!==true) return empty; omitted++;continue;}
            edges.push({from:source.id,to:target,x1:byId[source.id].x,y1:byId[source.id].y,
                x2:byId[target].x,y2:byId[target].y});
        }
    }
    return {nodes:nodes,edges:edges,size:size,omitted:omitted};
}
function starVertices(points,radius) {
    if ((points!==4 && points!==5) || typeof radius!=="number" || !isFinite(radius) || radius<=0 || radius>40) return [];
    var out=[], inner=radius*(points===4?0.34:0.45);
    for (var i=0;i<points*2;i++) {
        var a=-Math.PI/2+i*Math.PI/points, r=i%2?inner:radius;
        out.push({x:r*Math.cos(a),y:r*Math.sin(a)});
    }
    return out;
}
function hit(nodes,x,y) {
    if (!Array.isArray(nodes) || nodes.length>MAX_NODES || !isFinite(x) || !isFinite(y)) return "";
    var id="", best=22*22;
    nodes.forEach(function(n){
        var d=(n.x-x)*(n.x-x)+(n.y-y)*(n.y-y);
        if (d<best) {best=d;id=n.id;}
    });
    return id;
}
function step(nodes,id,direction) {
    if (!Array.isArray(nodes) || !nodes.length || (direction!==1 && direction!==-1)) return "";
    var i=nodes.findIndex(function(n){return n.id===id;});
    if (i<0) return nodes[direction>0?0:nodes.length-1].id;
    return nodes[(i+direction+nodes.length)%nodes.length].id;
}
