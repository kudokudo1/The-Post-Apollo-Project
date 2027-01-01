/* Native screenshot geometry receipt; no production renderer changes. */
function emitReceipt(name, content, hours, days, pixelWidth, pixelHeight) {
    if (!content || !hours || !days || hours.count!==6 || days.count!==3
            || content.width<=0 || content.height<=0) return false;
    const sx=pixelWidth/content.width, sy=pixelHeight/content.height;
    function mapped(repeater, count) {
        const result=[];
        for(let i=1;i<count;i++) {
            const cell=repeater.itemAt(i);
            const divider=cell?.children.find(item=>item.objectName==="weather-forecast-divider");
            if(!divider || !divider.visible || divider.width<=0 || divider.height<=0) return null;
            const p=divider.mapToItem(content,0,0);
            const q=divider.mapToItem(content,divider.width,divider.height);
            result.push({index:i,x:p.x*sx,y:p.y*sy,width:(q.x-p.x)*sx,height:(q.y-p.y)*sy});
        }
        return result;
    }
    const hour=mapped(hours,6),day=mapped(days,3);
    if(!hour||!day)return false;
    for(let i=0;i<2;i++)if(Math.abs(day[i].x-hour[(i+1)*2-1].x)>3)return false;
    console.info("FORECAST_DIVIDER_GEOMETRY "+JSON.stringify({name,width:pixelWidth,height:pixelHeight,hour,day}));
    return true;
}
