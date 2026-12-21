.pragma library

// Same text glyph as the managed CrossCloseButton, not letter X or multiply.
// This is only the legend; the physical B button remains a Back control.
var glyph = "\u0F12\uFE0E";
// Measured against the Jomolhari fallback raster, not the text line
// box. The older full-size mark's bottom point met the round Deck cap.
function pixelSize(width) { return Math.max(8, Math.round(width * 20 / 34) - 2); }
function opticalInsetX() { return .75; }
function opticalInsetY() { return -3; }
