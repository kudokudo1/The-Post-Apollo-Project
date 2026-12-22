.pragma library

// #5209 case-study clearances, in output logical pixels. Use the maximum
// supported cartridge throat, not the current, possibly narrower media.
var dockGap = 24;
var hdmiOverhead = 46;
var hdmiLeft = 15;
var casingClearance = 2;
var throatSide = 10;

function minimumHeight(width) { return width >= 270 ? 260 : 168; }

function fit(width, bottom, legacyTop, topLimit, outputRoom, cableClearance, openerHeight) {
    if (![width,bottom,legacyTop,topLimit,outputRoom,cableClearance,openerHeight].every(Number.isFinite)) return null;
    const target = Math.max(minimumHeight(width), Math.floor(bottom-legacyTop));
    const top = bottom-target;
    if (width < 148 || target < 168 || top < topLimit
            || outputRoom < dockGap+width+cableClearance
            || openerHeight <= 0 || openerHeight > 42)
        return null;
    return { top, height:target };
}

function coordinates(width,height,openerHeight,usbWidth) {
    // Pitch and the shoulder envelopes at full shared connector scale.
    const pitch=26, half=12;
    const red=height-22, white=red-2*pitch, speaker=white-pitch;
    const openerTop=Math.floor(Math.min((height-openerHeight)/2,
        speaker-half-casingClearance-openerHeight));
    return { usbCenter:throatSide-casingClearance-usbWidth/2,
        lineCenter:width+3, red, yellow:red-pitch, white, speaker, openerTop };
}

// Centered mouth; reserve both fully fitted heads on the straight case edge.
// Fixed maximum envelopes prevent a visual/audio mode from moving any port.
function flatBottom(width) {
    const usbHead=33*.8, trsHead=30*.8, bevel=10;
    const openingWidth=Math.floor(width-2*(bevel+casingClearance+Math.max(usbHead,trsHead)));
    // 195 is the production full-size disc ruler; the rail has 4px per side.
    if (openingWidth < 195+8) return null;
    return {openingWidth,usbCenter:bevel+usbHead/2,lineCenter:width-bevel-trsHead/2};
}
