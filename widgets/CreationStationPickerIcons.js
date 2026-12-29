.pragma library

// Original 16×16 integer-grid SVG path geometry. Matching standalone
// neutral artwork lives in assets/creation/picker. Native software and GPU
// use the same dynamically tinted SVG, no shader-dependent recoloring.
var paths = Object.freeze({
    square: "M2 2h12v1h-12zM2 3h1v1h-1zM13 3h1v1h-1zM2 4h1v1h-1zM13 4h1v1h-1zM2 5h1v1h-1zM13 5h1v1h-1zM2 6h1v1h-1zM13 6h1v1h-1zM2 7h1v1h-1zM13 7h1v1h-1zM2 8h1v1h-1zM13 8h1v1h-1zM2 9h1v1h-1zM13 9h1v1h-1zM2 10h1v1h-1zM13 10h1v1h-1zM2 11h1v1h-1zM13 11h1v1h-1zM2 12h1v1h-1zM13 12h1v1h-1zM2 13h12v1h-12z",
    circle: "M6 2h4v1h-4zM4 3h2v1h-2zM10 3h2v1h-2zM3 4h1v1h-1zM12 4h1v1h-1zM3 5h1v1h-1zM12 5h1v1h-1zM2 6h1v1h-1zM13 6h1v1h-1zM2 7h1v1h-1zM13 7h1v1h-1zM2 8h1v1h-1zM13 8h1v1h-1zM2 9h1v1h-1zM13 9h1v1h-1zM3 10h1v1h-1zM12 10h1v1h-1zM3 11h1v1h-1zM12 11h1v1h-1zM4 12h2v1h-2zM10 12h2v1h-2zM6 13h4v1h-4z",
    triangle: "M7 2h2v1h-2zM6 3h1v1h-1zM9 3h1v1h-1zM6 4h1v1h-1zM9 4h1v1h-1zM5 5h1v1h-1zM10 5h1v1h-1zM5 6h1v1h-1zM10 6h1v1h-1zM4 7h1v1h-1zM11 7h1v1h-1zM4 8h1v1h-1zM11 8h1v1h-1zM3 9h1v1h-1zM12 9h1v1h-1zM3 10h1v1h-1zM12 10h1v1h-1zM2 11h12v1h-12z",
    star: "M7 2h2v1h-2zM7 3h2v1h-2zM7 4h2v1h-2zM6 5h4v1h-4zM5 6h6v1h-6zM2 7h12v1h-12zM2 8h12v1h-12zM5 9h6v1h-6zM6 10h4v1h-4zM7 11h2v1h-2zM7 12h2v1h-2zM7 13h2v1h-2z"
});
function svg(shape, ink) {
    if (!Object.prototype.hasOwnProperty.call(paths,shape)) return "";
    return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 16 16" width="16" height="16" shape-rendering="crispEdges"><path fill="'+ink+'" d="'+paths[shape]+'"/></svg>';
}
