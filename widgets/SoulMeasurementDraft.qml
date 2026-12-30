import QtQuick

// Session-only geometric instrument. Nothing here adds artwork or edits a
// document. Angle lock is an explicit optional constraint for straight Figure.
QtObject {
    id:root
    property var protractors:({})
    property var directions:({})
    property var activeDirection:null
    property int selectedAngle:0
    property int snapStep:1
    property bool angleLock:false
    readonly property var snapSteps:[1,5,15,30,45,90]
    function clone(v){return JSON.parse(JSON.stringify(v));}
    function retain(records,id,value){if(!records[id]&&Object.keys(records).length>=256)delete records[Object.keys(records)[0]];records[id]=value;}
    function valid(x,y){return Number.isFinite(x)&&Number.isFinite(y);}
    function record(id,mode){return mode==="protractor"?protractors[id]??null:directions[id]??null;}
    function point(x,y){return [Math.round(x*100)/100,Math.round(y*100)/100];}
    function distance(a,b){return Math.hypot(b[0]-a[0],b[1]-a[1]);}
    function angleBetween(points){if(!points||points.length!==3)return null;
        const p=points[0],a=points[1],b=points[2],len=distance(p,a)*distance(p,b);
        if(len<.000001)return null;
        return Math.acos(Math.max(-1,Math.min(1,((a[0]-p[0])*(b[0]-p[0])+(a[1]-p[1])*(b[1]-p[1]))/len)))*180/Math.PI;
    }
    function addPoint(id,x,y){
        if(!id||!valid(x,y))return false;
        const records=clone(protractors),previous=records[id]??[],p=point(x,y);
        const next=previous.length===3?[]:previous.slice();
        if(next.length&&distance(next[0],p)<.01)return false;
        next.push(p);retain(records,id,next);protractors=records;return true;
    }
    function clear(id,mode){
        const source=mode==="protractor"?protractors:directions;
        if(!source[id])return false;
        const next=clone(source);delete next[id];
        if(mode==="protractor")protractors=next;else directions=next;
        return true;
    }
    function normalize(a){return ((Math.round(a)%360)+360)%360;}
    function setAngle(a,id=""){if(!Number.isFinite(a))return false;selectedAngle=normalize(a);if(id&&directions[id]){const records=clone(directions),pair=records[id],p=pair[0],length=distance(p,pair[1]),r=selectedAngle*Math.PI/180;records[id]=[p,point(p[0]+Math.cos(r)*length,p[1]-Math.sin(r)*length)];directions=records;}return true;}
    function setSnap(step){if(!snapSteps.includes(step))return false;snapStep=step;return true;}
    function startDirection(id,x,y){
        if(!id||!valid(x,y))return false;
        activeDirection={id:id,start:point(x,y),before:directions[id]??null,angle:selectedAngle};return true;
    }
    function updateDirection(id,x,y){
        const active=activeDirection;if(!active||active.id!==id||!valid(x,y))return false;
        const a=active.start,b=point(x,y),length=distance(a,b);if(length<.01)return false;
        const angle=normalize(Math.round(Math.atan2(a[1]-b[1],b[0]-a[0])*180/Math.PI/snapStep)*snapStep);
        selectedAngle=angle;
        const r=angle*Math.PI/180,records=clone(directions);
        retain(records,id,[a,point(a[0]+Math.cos(r)*length,a[1]-Math.sin(r)*length)]);
        directions=records;return true;
    }
    function endDirection(){activeDirection=null;}
    function cancelDirection(){const a=activeDirection;if(!a)return false;const records=clone(directions);if(a.before)records[a.id]=a.before;else delete records[a.id];directions=records;selectedAngle=a.angle;activeDirection=null;return true;}
    function constrained(start,x,y,w,h){
        if(!angleLock||!start||!valid(x,y)||!valid(w,h))return [x,y];
        const r=selectedAngle*Math.PI/180,dx=Math.cos(r),dy=-Math.sin(r);
        let t=(x-start[0])*dx+(y-start[1])*dy,min=-Infinity,max=Infinity;
        // Intersect the infinite selected axis with the logical board bounds.
        function bound(p,d,limit){if(Math.abs(d)<1e-9)return;const a=-p/d,b=(limit-p)/d;min=Math.max(min,Math.min(a,b));max=Math.min(max,Math.max(a,b));}
        bound(start[0],dx,w);bound(start[1],dy,h);t=Math.max(min,Math.min(max,t));
        return point(start[0]+dx*t,start[1]+dy*t);
    }
}
