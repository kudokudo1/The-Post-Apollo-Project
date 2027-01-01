.pragma library
// Color only. No geometry, selection, source-ink, or palette authority.
function linear(c){return c<=.04045?c/12.92:Math.pow((c+.055)/1.055,2.4);}
function luminance(c){return .2126*linear(c.r)+.7152*linear(c.g)+.0722*linear(c.b);}
function contrastNeeded(c){return c.a>0&&luminance(c)<.10;}
function contrastRatio(a,b){const x=luminance(a),y=luminance(b);return (Math.max(x,y)+.05)/(Math.min(x,y)+.05);}
function preserveFace(ink,state,base){return contrastRatio(ink,state)>=3?state:base;}

// Palette selection uses the ordinary yellow face even when the star's
// luminance is similar but hue remains distinct. Yellow/neighbouring hues
// (orange through yellow-green) need the opposite magenta face; very light
// neutrals also choose magenta when that improves measured contrast.
function paletteReverseSelected(ink, yellow, magenta) {
    if (ink.a<=0) return false;
    const hi=Math.max(ink.r,ink.g,ink.b),lo=Math.min(ink.r,ink.g,ink.b);
    const chroma=hi-lo;
    let hue=-1;
    if(chroma>0) {
        if(hi===ink.r) hue=60*((ink.g-ink.b)/chroma+6)%360;
        else if(hi===ink.g) hue=60*((ink.b-ink.r)/chroma+2);
        else hue=60*((ink.r-ink.g)/chroma+4);
    }
    const nearYellow=hue>=30&&hue<=90&&chroma>=.18&&luminance(ink)>=.22;
    return nearYellow || (contrastRatio(ink,yellow)<3 && contrastRatio(ink,magenta)>=3);
}
