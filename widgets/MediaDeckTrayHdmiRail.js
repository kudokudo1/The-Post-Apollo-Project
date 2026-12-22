.pragma library

// Geometry in the Tray's top-edge coordinates. Keep Mic In fixed at the
// right; only make enough room inboard for the additional HDMI opening.
function place(width, corner, usbWidth, hdmiWidth, selectorWidth) {
    const micX = width-corner-1-usbWidth;
    const originalUsbX = Math.round(width*.72-usbWidth/2);
    const minimumUsbX = corner+4+selectorWidth+4;
    const separation = 3;
    const lastUsbX = micX-separation-hdmiWidth-separation-usbWidth;
    if (lastUsbX < minimumUsbX)
        return {fits:false,usbX:originalUsbX,micX,hdmiX:0};
    const usbX = Math.min(originalUsbX,lastUsbX);
    const available = micX-(usbX+usbWidth);
    const hdmiX = usbX+usbWidth+(available-hdmiWidth)/2;
    return {fits:true,usbX,micX,hdmiX};
}
