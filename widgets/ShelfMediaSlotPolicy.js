// Slot faces up. The leading bottom edge approaches down across its mouth.
function canReceive(port, pose, width) {
    if (!port?.visible || !pose || !Number.isFinite(width) || width <= 0 || width > port.aperture
            || ![pose.x,pose.y,pose.width,pose.height,port.point.x,port.point.y].every(Number.isFinite)
            || Math.abs(pose.width-width) > .5) return false;
    const edge = pose.y+pose.height, depth = edge-port.point.y;
    return depth >= -7 && depth <= Math.min(22,pose.height*.4)
        && Math.abs(pose.x+width/2-port.point.x) <= Math.min(18,Math.max(2,(port.aperture-width)/2));
}
function ejectPosition(port, width, height) {
    if (!port?.visible || ![width,height].every(Number.isFinite) || width<=0 || height<=0 || width>port.aperture)
        return null;
    const x=port.point.x-width/2, y=port.point.y-height-14;
    return x>=4 && x+width<=port.screen.width-4 && y>=4 ? {x,y} : null;
}
