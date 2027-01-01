.pragma library
// The caller explicitly admits translation-only custom art. Track bindable
// ancestor x/y, rotation and scale, but do not read QQuickItem.transform's
// non-bindable list inside a binding. Verify actual mapped basis instead.
function translatedOrigin(source, layer) {
    let item=source, x=0, y=0;
    while(item && item!==layer) {
        if(item.rotation!==0 || item.scale!==1)
            return null;
        x+=item.x; y+=item.y;
        item=item.parent;
    }
    if(item!==layer || !source) return null;
    const a=source.mapToItem(layer,0,0), b=source.mapToItem(layer,1,0), c=source.mapToItem(layer,0,1);
    if (![x,y,a.x,a.y,b.x,b.y,c.x,c.y].every(Number.isFinite)) return null;
    const epsilon=0.0001;
    if(Math.abs(a.x-x)>epsilon || Math.abs(a.y-y)>epsilon
            || Math.abs(b.x-a.x-1)>epsilon || Math.abs(b.y-a.y)>epsilon
            || Math.abs(c.x-a.x)>epsilon || Math.abs(c.y-a.y-1)>epsilon)
        return null;
    return Qt.point(x,y);
}
