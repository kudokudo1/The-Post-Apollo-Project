.pragma library

// #5209 case-study clearances, in output logical pixels. Use the maximum
// supported cartridge throat, not the current, possibly narrower media.
var dockGap = 24;
var hdmiOverhead = 46;
var hdmiLeft = 15;
var casingClearance = 2;
var throatSide = 10;

function minimumHeight(width) { return width >= 270 ? 260 : 168; }

function fit(width, bottom, legacyTop, topLimit, outputRoom, cableClearance, openerHeight, coreWidth = width) {
    if (![width,bottom,legacyTop,topLimit,outputRoom,cableClearance,openerHeight].every(Number.isFinite)) return null;
    const target = Math.max(minimumHeight(coreWidth), Math.floor(bottom-legacyTop));
    const top = bottom-target;
    if (width < 148 || target < 168 || top < topLimit
            || outputRoom < dockGap+width+cableClearance
            || openerHeight <= 0 || openerHeight > 42)
        return null;
    return { top, height:target };
}

function coordinates(width,height,openerHeight,usbWidth,speakerPresent=true) {
    // Pitch and the shoulder envelopes at full shared connector scale.
    const pitch=26, half=12;
    const red=height-22, white=red-2*pitch, speaker=white-pitch;
    const openerTop=Math.floor(Math.min((height-openerHeight)/2,
        (speakerPresent ? speaker : white)-half-casingClearance-openerHeight));
    return { usbCenter:throatSide-casingClearance-usbWidth/2,
        lineCenter:width+3, red, yellow:red-pitch, white, speaker, openerTop };
}

// Geometry only: use the mounted plug and collar envelopes, never the
// current disc, to decide where the two bottom connectors sit.
function flatBottom(width, usbHead, trsHead) {
    const bevel=10;
    const shoulder=bevel+casingClearance+Math.max(usbHead,trsHead);
    return {openingWidth:Math.max(0,Math.floor(width-2*shoulder)),
        usbCenter:bevel+usbHead/2,lineCenter:width-bevel-trsHead/2};
}

function responsiveWidth(core, available, usbHead, trsHead) {
    const needed = Math.ceil(Math.min(195,Math.floor(core*.675))+8
        + 2*(10+casingClearance+Math.max(usbHead,trsHead)));
    return Math.max(core,Math.min(Math.floor(available),needed));
}
