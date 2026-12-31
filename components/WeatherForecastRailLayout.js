.pragma library

// A day cell spans exactly two adjacent hour cells and their internal gap.
// Rows sharing width, origin and gap therefore share boundaries at 2/4.
function cellWidth(width,gap,columns) {
    return Math.max(0,(width-gap*(columns-1))/columns);
}
function dayWidth(width,gap) {
    return cellWidth(width,gap,6)*2+gap;
}

// Thin translucent lines at fractional coordinates can vanish in Qt's
// software scenegraph. Keep the shared boundary but align its paint to a
// whole logical pixel. Both rows use the same global rail origin.
function dividerOffset(cellX, railX) {
    return Math.round(cellX+railX)-cellX-railX;
}

function validPercent(value) {
    return value!==null && value!==undefined && typeof value!=="boolean"
        && String(value).trim()!=="" && Number.isFinite(Number(value))
        && Number(value)>=0 && Number(value)<=100;
}
