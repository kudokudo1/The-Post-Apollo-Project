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
    visible:!!selection||!!lasso||!!gradient
    renderTarget:Canvas.Image
    onSelectionChanged:requestPaint();onLassoChanged:requestPaint();onGradientChanged:requestPaint()
    onZoomChanged:requestPaint();onPanXChanged:requestPaint();onPanYChanged:requestPaint()
    onWidthChanged:requestPaint();onHeightChanged:requestPaint();onVisibleChanged:if(visible)requestPaint()
    onPaint:{
        const ctx=getContext("2d");ctx.reset();ctx.clearRect(0,0,width,height);
        const x=q=>q*zoom-panX,y=q=>q*zoom-panY;
        if(selection?.runs?.length){
            ctx.fillStyle="rgba(255,0,180,.16)";ctx.beginPath();
            for(const r of selection.runs)ctx.rect(x(r.x),y(r.y),r.w*zoom,zoom);ctx.fill();
            ctx.strokeStyle=Colors.magenta;ctx.lineWidth=1;ctx.beginPath();
            const rows={};for(const r of selection.runs)(rows[r.y]??(rows[r.y]=[])).push(r);
            function edge(run,other,yy){let at=run.x,end=run.x+run.w;for(const q of other){if(q.x+q.w<=at)continue;if(q.x>=end)break;if(q.x>at){ctx.moveTo(x(at),y(yy));ctx.lineTo(x(Math.min(end,q.x)),y(yy));}at=Math.max(at,q.x+q.w);if(at>=end)break;}if(at<end){ctx.moveTo(x(at),y(yy));ctx.lineTo(x(end),y(yy));}}
            for(const r of selection.runs){ctx.moveTo(x(r.x),y(r.y));ctx.lineTo(x(r.x),y(r.y+1));ctx.moveTo(x(r.x+r.w),y(r.y));ctx.lineTo(x(r.x+r.w),y(r.y+1));edge(r,rows[r.y-1]??[],r.y);edge(r,rows[r.y+1]??[],r.y+1);}ctx.stroke();
        }
        if(lasso?.points?.length){ctx.strokeStyle=Colors.yellow;ctx.lineWidth=1;ctx.beginPath();lasso.points.forEach((p,i)=>{if(i===0)ctx.moveTo(x(p[0]),y(p[1]));else ctx.lineTo(x(p[0]),y(p[1]));});ctx.stroke();}
        if(gradient){ctx.strokeStyle=Colors.yellow;ctx.lineWidth=1;ctx.beginPath();ctx.moveTo(x(gradient.start[0]),y(gradient.start[1]));ctx.lineTo(x(gradient.end[0]),y(gradient.end[1]));ctx.stroke();}
    }
}