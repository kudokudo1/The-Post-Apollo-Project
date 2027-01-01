.pragma library

// Exact Unicode cmap of the established Nerd Fonts Gohu 11 Mono:
// upstream commit adbd16ab7ca911eaca7ce3b0f2b7994207c7ecae,
// blob 7b4dcf61d99e2acf38c82a1d8b7faa399b7371c3.
// These are actual format-12 Unicode ranges, not lookalike substitutions.
// A compound mark stays one run: if any component is missing, preserve
// the renderer's existing fallback family and Qt's normal fallback/shaping.
var preferredFamily = "GohuFont 11 Nerd Font Mono";
var ranges = Object.freeze([[0x20,0x7e],[0xa0,0xff],[0x23fb,0x23fe],[0x2500,0x259f],[0x2630,0x2630],[0x2665,0x2665],[0x26a1,0x26a1],[0x276c,0x2771],[0x2800,0x28ff],[0x2b58,0x2b58],[0xe000,0xe00a],[0xe0a0,0xe0a3],[0xe0b0,0xe0c8],[0xe0ca,0xe0ca],[0xe0cc,0xe0d2],[0xe0d4,0xe0d4],[0xe0d6,0xe0d7],[0xe200,0xe2a9],[0xe300,0xe3e3],[0xe5fa,0xe6bb],[0xe700,0xe958],[0xea60,0xea88],[0xea8a,0xea8c],[0xea8f,0xeac7],[0xeac9,0xeac9],[0xeacc,0xeb09],[0xeb0b,0xeb4e],[0xeb50,0xec5e],[0xec60,0xec84],[0xed00,0xefcf],[0xf000,0xf385],[0xf400,0xf533],[0xf0001,0xf1af0]]);

function supportsCodePoint(n) {
    return ranges.some(r=>n>=r[0]&&n<=r[1]);
}
function characters(value,styled) {
    var ink=String(value??"");
    if(styled){
        // Existing icon markup uses font color and basic inline styling.
        // Unknown markup is intentionally left on the old renderer.
        ink=ink.replace(/<\/?(?:font|b|i|u|s)\b[^>]*>/gi,"")
            .replace(/&(?:amp|lt|gt|quot|apos);/g,e=>({"&amp;":"&","&lt;":"<","&gt;":">","&quot;":'"',"&apos;":"'"}[e]));
        if(/[<>]|&(?:#|[a-zA-Z])/.test(ink))return null;
    }
    return ink;
}
function supportsRun(value,styled=false) {
    const ink=characters(value,styled);
    if(!ink||!ink.trim())return false;
    for(const ch of ink)if(!supportsCodePoint(ch.codePointAt(0)))return false;
    return true;
}
function familyFor(value,legacyFamily,styled=false) {
    return supportsRun(value,styled)?preferredFamily:legacyFamily;
}
