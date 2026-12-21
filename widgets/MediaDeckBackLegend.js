.pragma library

// Same text glyph as the managed CrossCloseButton, not letter X or multiply.
// This is only the legend; the physical B button remains a Back control.
var glyph = "\u0F12\uFE0E";
function pixelSize(width) { return Math.round(width * 20 / 34); }
function opticalInset(width, size) {
    const offsets = {14:-1, 15:-1, 16:-3, 17:-3, 18:-2, 20:-2};
    return offsets[size] ?? -Math.round(width * 2 / 34);
}
