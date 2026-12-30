.pragma library
// Color only. No geometry, selection, source-ink, or palette authority.
function linear(c){return c<=.04045?c/12.92:Math.pow((c+.055)/1.055,2.4);}
function luminance(c){return .2126*linear(c.r)+.7152*linear(c.g)+.0722*linear(c.b);}
function contrastNeeded(c){return c.a>0&&luminance(c)<.10;}
function contrastRatio(a,b){const x=luminance(a),y=luminance(b);return (Math.max(x,y)+.05)/(Math.min(x,y)+.05);}
function preserveFace(ink,state,base){return contrastRatio(ink,state)>=3?state:base;}
