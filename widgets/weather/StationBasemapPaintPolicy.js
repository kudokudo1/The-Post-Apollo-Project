.pragma library

// Natural Earth static geometry uses the same equirectangular projection as
// StationMapProjectionPolicy. Validate each path once, reject offscreen
// wrapped copies from its bounds, then draw only visible vertices. No
// per-vertex viewport normalization, object allocation or permanent map cache.
function viewport(width, height, clamped) {
    if (!(width > 0 && height > 0) || !clamped
            || !isFinite(width) || !isFinite(height))
        return null;
    return {width:width, height:height, zoom:clamped.zoom,
            centerLon:clamped.centerLon, centerLat:clamped.centerLat};
}
function prepare(points, minimum) {
    if (!Array.isArray(points) || points.length < minimum)
        return null;
    let west=Infinity, east=-Infinity, south=Infinity, north=-Infinity;
    for(let i=0;i<points.length;i++) {
        const p=points[i];
        if(!Array.isArray(p)||p.length<2)
            return null;
        const lon=Number(p[0]),lat=Number(p[1]);
        if(!isFinite(lon)||!isFinite(lat)||Math.abs(lat)>90)
            return null;
        west=Math.min(west,lon);east=Math.max(east,lon);
        south=Math.min(south,lat);north=Math.max(north,lat);
    }
    return {points:points,west:west,east:east,south:south,north:north};
}
function projectX(lon, view) {
    // Preserve the arithmetic order of projectUnwrapped for pixel fidelity.
    return view.width/2+((lon-view.centerLon)/360)*view.width*view.zoom;
}
function projectY(lat, view) {
    return view.height/2-((lat-view.centerLat)/180)*view.height*view.zoom;
}
function intersects(path, offset, view) {
    return !!path&&!!view
        && projectX(path.east+offset,view)>=0
        && projectX(path.west+offset,view)<=view.width
        && projectY(path.south,view)>=0
        && projectY(path.north,view)<=view.height;
}
function trace(ctx, path, offset, view, closed) {
    if(!intersects(path,offset,view))
        return false;
    const points=path.points;
    ctx.beginPath();
    ctx.moveTo(projectX(Number(points[0][0])+offset,view),
               projectY(Number(points[0][1]),view));
    for(let i=1;i<points.length;i++)
        ctx.lineTo(projectX(Number(points[i][0])+offset,view),
                   projectY(Number(points[i][1]),view));
    if(closed)ctx.closePath();
    return true;
}
