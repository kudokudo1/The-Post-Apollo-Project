// Position the dragged disc by its hole, using the same grabbed pixel and
// output-edge clamp as the desktop token. A cancellation is not a position.
function carriedCenter(pointer, grab, face, output) {
    if (!pointer || !grab || !face || !output
            || ![pointer.x,pointer.y,grab.x,grab.y,face.width,face.height,output.width,output.height].every(Number.isFinite)
            || pointer.x < 0 || pointer.y < 0 || pointer.x > output.width || pointer.y > output.height
            || face.width <= 0 || face.height <= 0 || face.width > output.width || face.height > output.height
            || grab.x < 0 || grab.y < 0 || grab.x > face.width || grab.y > face.height) return null;
    return {
        x: Math.max(0,Math.min(output.width-face.width,pointer.x-grab.x))+face.width/2,
        y: Math.max(0,Math.min(output.height-face.height,pointer.y-grab.y))+face.height/2
    };
}

function withinSpindle(well, point, radius) {
    if (!well || !point || !Number.isFinite(radius) || radius <= 0) return false;
    const dx = point.x-well.x, dy = point.y-well.y;
    return dx*dx+dy*dy <= radius*radius;
}
