import QtQuick
import "../components"
Canvas{
    id:root
    required property var selection
    required property var lasso
    required property var gradient
    required property real zoom
    required property real panX
    required property real panY
    property bool borderVisible:true
    property bool highlightOutside:false
    onBorderVisibleChanged:requestPaint();onHighlightOutsideChanged:requestPaint()
    visible:!!selection||!!lasso||!!gradient
    renderTarget:Canvas.Image
    onSelectionChanged:requestPaint();onLassoChanged:requestPaint();onGradientChanged:requestPaint()
    onZoomChanged:requestPaint();onPanXChanged:requestPaint();onPanYChanged:requestPaint()
    onWidthChanged:requestPaint();onHeightChanged:requestPaint();onVisibleChanged:if(visible)requestPaint()
    onPaint:{
        const ctx=getContext("2d");ctx.reset();ctx.clearRect(0,0,width,height);
        const x=q=>q*zoom-panX,y=q=>q*zoom-panY;
        if(selection&&highlightOutside){
            const l=Math.max(0,x(0)),t=Math.max(0,y(0)),r=Math.min(width,x(selection.width)),b=Math.min(height,y(selection.height));
            if(r>l&&b>t){ctx.fillStyle="rgba(0,0,0,.42)";ctx.fillRect(l,t,r-l,b-t);}
            ctx.globalCompositeOperation="destination-out";
        }
        if(selection?.runs?.length){
            const lowX=Math.floor(panX/zoom)-1,highX=Math.ceil((panX+width)/zoom)+1,lowY=Math.floor(panY/zoom)-1,highY=Math.ceil((panY+height)/zoom)+1;
            const visibleRuns=selection.runs.filter(r=>r.y>=lowY-1&&r.y<=highY+1&&r.x+r.w>=lowX&&r.x<=highX);
            ctx.fillStyle=highlightOutside?"#ffffff":"rgba(255,0,180,.16)";ctx.beginPath();
            for(const r of visibleRuns)if(r.y>=lowY&&r.y<=highY){const left=Math.max(r.x,lowX),right=Math.min(r.x+r.w,highX);if(right>left)ctx.rect(x(left),y(r.y),(right-left)*zoom,zoom);}if(highlightOutside||borderVisible)ctx.fill();ctx.globalCompositeOperation="source-over";
            ctx.strokeStyle=Colors.magenta;ctx.lineWidth=1;ctx.beginPath();
            const rows={};for(const r of visibleRuns)(rows[r.y]??(rows[r.y]=[])).push(r);
            function edge(run,other,yy){let at=Math.max(run.x,lowX),end=Math.min(run.x+run.w,highX),lo=0,hi=other.length;while(lo<hi){const mid=(lo+hi)>>1;if(other[mid].x+other[mid].w<=at)lo=mid+1;else hi=mid;}for(let i=lo;i<other.length;i++){const q=other[i];if(q.x>=end)break;if(q.x>at){ctx.moveTo(x(at),y(yy));ctx.lineTo(x(Math.min(end,q.x)),y(yy));}at=Math.max(at,q.x+q.w);if(at>=end)break;}if(at<end){ctx.moveTo(x(at),y(yy));ctx.lineTo(x(end),y(yy));}}
            for(const r of visibleRuns){if(r.y<lowY||r.y>highY)continue;if(r.x>=lowX&&r.x<=highX){ctx.moveTo(x(r.x),y(r.y));ctx.lineTo(x(r.x),y(r.y+1));}if(r.x+r.w>=lowX&&r.x+r.w<=highX){ctx.moveTo(x(r.x+r.w),y(r.y));ctx.lineTo(x(r.x+r.w),y(r.y+1));}edge(r,rows[r.y-1]??[],r.y);edge(r,rows[r.y+1]??[],r.y+1);}if(borderVisible)ctx.stroke();
        }
        ctx.globalCompositeOperation="source-over";
        if(lasso?.points?.length){
            ctx.strokeStyle=Colors.yellow;ctx.lineWidth=1;ctx.beginPath();
            if(lasso.shape?.mode==="ellipse"&&lasso.start&&lasso.end){
                const cx=(x(lasso.start[0])+x(lasso.end[0]))/2,cy=(y(lasso.start[1])+y(lasso.end[1]))/2;
                const rx=Math.abs(x(lasso.end[0])-x(lasso.start[0]))/2,ry=Math.abs(y(lasso.end[1])-y(lasso.start[1]))/2,k=.5522847498;
                ctx.moveTo(cx+rx,cy);ctx.bezierCurveTo(cx+rx,cy+k*ry,cx+k*rx,cy+ry,cx,cy+ry);ctx.bezierCurveTo(cx-k*rx,cy+ry,cx-rx,cy+k*ry,cx-rx,cy);ctx.bezierCurveTo(cx-rx,cy-k*ry,cx-k*rx,cy-ry,cx,cy-ry);ctx.bezierCurveTo(cx+k*rx,cy-ry,cx+rx,cy-k*ry,cx+rx,cy);
            }else lasso.points.forEach((p,i)=>{if(i===0)ctx.moveTo(x(p[0]),y(p[1]));else ctx.lineTo(x(p[0]),y(p[1]));});
            if(lasso.shape){ctx.closePath();ctx.fillStyle="rgba(255,215,0,.12)";ctx.fill();ctx.setLineDash([4,3]);}
            ctx.stroke();ctx.setLineDash([]);
        }
        if(gradient){ctx.strokeStyle=Colors.yellow;ctx.lineWidth=1;ctx.beginPath();ctx.moveTo(x(gradient.start[0]),y(gradient.start[1]));ctx.lineTo(x(gradient.end[0]),y(gradient.end[1]));ctx.stroke();}
    }
}