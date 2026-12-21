import QtQuick
import "MediaFormatArtwork.js" as Formats

// Paint only a receipt-provided cover over the physical print area, never
// replacing the stock disc or covering its rim, label rim or spindle.
Canvas {
    required property var discMask
    property string coverPng: ""
    readonly property string imageSource: Formats.coverPngUrl(coverPng)
    property string loadedSource: ""
    visible: !!discMask && !!imageSource
    antialiasing: true
    // No file lookups: imageSource accepts one bounded inline PNG receipt.
    function syncImage() {
        if (!available) return
        if (loadedSource !== imageSource) {
            if (loadedSource) unloadImage(loadedSource)
            loadedSource = imageSource
            if (loadedSource) loadImage(loadedSource)
        }
        requestPaint()
    }
    onAvailableChanged: syncImage()
    onImageSourceChanged: syncImage()
    onImageLoaded: requestPaint()
    onDiscMaskChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onPaint: {
        const ctx = getContext("2d");
        ctx.reset();
        ctx.clearRect(0, 0, width, height);
        if (!discMask || !loadedSource || !isImageLoaded(loadedSource)) return;
        // The Canvas matches Image.paintedWidth/Height. Transform once from
        // exact SVG coordinates, including the differently trimmed WAV mini.
        const side = width / discMask.view;
        ctx.scale(side, height / discMask.view);
        ctx.translate(-discMask.origin, -discMask.origin);
        const outer = discMask.outer;
        const halfTurn = 2 * Math.PI;
        ctx.beginPath();
        ctx.moveTo(discMask.cx + outer, discMask.cy);
        ctx.arc(discMask.cx, discMask.cy, outer, 0, halfTurn, false);
        ctx.closePath();
        ctx.moveTo(discMask.hx + discMask.inner, discMask.hy);
        ctx.arc(discMask.hx, discMask.hy, discMask.inner, 0, halfTurn, true);
        ctx.closePath();
        ctx.clip();
        ctx.drawImage(loadedSource, discMask.cx - outer, discMask.cy - outer,
                      2 * outer, 2 * outer);
    }
}
