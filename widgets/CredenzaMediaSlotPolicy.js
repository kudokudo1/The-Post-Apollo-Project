// Slot faces up. Rectangular cassettes retain their leading-edge feed.
// Round carriers may approach from the leading edge all the way to their
// center over the visible mouth; the exact physical width must still fit.
function canReceive(port, pose, width, disc = false) {
    if (!port?.visible || !pose || !Number.isFinite(width) || width <= 0 || width > port.aperture
            || ![pose.x,pose.y,pose.width,pose.height,port.point.x,port.point.y].every(Number.isFinite)
            || Math.abs(pose.width-width) > .5) return false;
    const edge = pose.y+pose.height, depth = edge-port.point.y;
    if (disc) {
        if (width < 32 || Math.abs(pose.height-width) > .5) return false;
        const radius=width/2, cx=pose.x+radius, cy=pose.y+pose.height/2;
        // A bounded snap to the mouth center, not a screen-wide drop zone.
        // Near-fit carriers may be a few pixels off-center because the same
        // seated owner subsequently centers them, never resizes them.
        const dx=Math.abs(cx-port.point.x), dy=cy-port.point.y;
        const sideSnap=Math.min(24,Math.max(7,(port.aperture-width)/2+7));
        const lowerSnap=Math.min(12,Math.max(6,radius*.12));
        return dx<=sideSnap && dy<=lowerSnap
            && Math.hypot(Math.max(0,dx-port.aperture/2),dy)<=radius+7;
    }
    return depth >= -7 && depth <= Math.min(22,pose.height*.4)
        && Math.abs(pose.x+width/2-port.point.x) <= Math.min(18,Math.max(2,(port.aperture-width)/2));
}
function ejectPosition(port, width, height) {
    if (!port?.visible || ![width,height].every(Number.isFinite) || width<=0 || height<=0 || width>port.aperture)
        return null;
    const x=port.point.x-width/2, y=port.point.y-height-14;
    return x>=4 && x+width<=port.screen.width-4 && y>=4 ? {x,y} : null;
}
