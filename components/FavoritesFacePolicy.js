.pragma library
// Canonical AppControl expressive Favorites face and timing.
var BLINK_MIN=6500;
var BLINK_RANGE=6000;
var DOUBLE_CHANCE=.38;
var BLINK_MS=170;
var GAP_MS=125;
var PULSE_MS=420;
function face(hovered,pressed,pulsing,blinking){return hovered||pressed||pulsing?"(˶ˆᗜˆ˵)":blinking?"(˵-ᴗ-˵)":"(˵✧ᴗ✧˵)";}
