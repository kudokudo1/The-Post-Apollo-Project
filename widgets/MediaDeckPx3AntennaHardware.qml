import QtQuick

// Art only. The owner places the fixed port and independently moves the plug
// and mast; this Canvas has no input region, timer or radio state.
Item {
    id: hardware
    readonly property int renderDensity: 3
    required property string part
    property real headY: 14
    property bool seated: true
    property real collarPhase: 1
    onCollarPhaseChanged: inkCanvas.requestPaint()
    // The sidewall bracket carries an upward-facing socket. Its mating
    // face is horizontal; the antenna rests exactly on it from above.
    readonly property real mouthX: 25
    readonly property real mouthY: 58
    readonly property real mastHingeX: mouthX
    readonly property real mastHingeY: mouthY-9
    readonly property real machiningMouthX: 34
    readonly property real machiningMouthY: 56
    // Preserve the same manufactured rim and collar diameter. The original
    // machining profile is rotated a quarter turn around the actual face.
    readonly property real matingRimTop: machiningMouthY-5.3
    readonly property real matingRimHeight: 10.6
    readonly property real matingMetalTop: matingRimTop+.46
    readonly property real matingMetalHeight: matingRimHeight-.92
    readonly property point contactCenter: Qt.point(mouthX,mouthY)
    readonly property point contactOutward: Qt.point(0,-1)
    readonly property point seatedContact: contactCenter
    function orientMatingFace(ctx) {
        ctx.translate(mouthX,mouthY);
        ctx.rotate(Math.PI/2);
        ctx.translate(-machiningMouthX,-machiningMouthY);
    }

    onHeadYChanged: inkCanvas.requestPaint()
    onSeatedChanged: inkCanvas.requestPaint()
    onPartChanged: inkCanvas.requestPaint()

    function shape(ctx, x, y, w, h, r, ink) {
        ctx.beginPath();
        ctx.roundedRect(x,y,w,h,r,r);
        ctx.fillStyle = ink;
        ctx.fill();
    }
    function alloy(ctx,x,y,w,h,horizontal) {
        const ink = ctx.createLinearGradient(x,y,x+(horizontal?w:0),y+(horizontal?0:h));
        // Match the shared fixed-jack metal rather than the old lavender cast.
        ink.addColorStop(0, "#443B4A");
        ink.addColorStop(.22, "#B4AEB8");
        ink.addColorStop(.46, "#E0D9E1");
        ink.addColorStop(.68, "#77707E");
        ink.addColorStop(1, "#2E2636");
        return ink;
    }

    function fixedPort(ctx) {
        // Rigid support remains physically joined to the right sidewall;
        // the platform sits below the mating face, never atop the plug.
        shape(ctx,mouthX+3.8,mouthY+1.3,width-mouthX-3.8,4.7,.8,"#251e2c");
        shape(ctx,mouthX+4.1,mouthY+1.8,width-mouthX-4.1,3.7,.65,
            alloy(ctx,mouthX+4.1,mouthY+1.8,width-mouthX-4.1,3.7,false));
        ctx.save();orientMatingFace(ctx);
        // Shallow machined socket plate, not a hollow socket cup.
        shape(ctx, machiningMouthX, matingRimTop, 6, matingRimHeight, 1.05, "#251e2c");
        shape(ctx, machiningMouthX+.42, matingMetalTop, 5.58, matingMetalHeight, .8,
            alloy(ctx,machiningMouthX,matingMetalTop,6,matingMetalHeight,false));
        shape(ctx, machiningMouthX+.45, 53.1, 1.08, 5.8, .24, "#5a5263");
        shape(ctx, machiningMouthX+3.45, 51.87, .46, 8.22, .2, "#8e8496");
        if (!seated) {
            const gold = ctx.createLinearGradient(0,55.2,0,56.8);
            gold.addColorStop(0, "#efd390");
            gold.addColorStop(.42, "#cfa657");
            gold.addColorStop(1, "#8f6c32");
            shape(ctx, machiningMouthX-2.05, machiningMouthY-.7, 2.24, 1.4, .55, gold);
        }
        ctx.restore();
    }

    function plug(ctx) {
        ctx.save();orientMatingFace(ctx);
        // Thin chrome collar with a rounded domed back and a flat mating face.
        shape(ctx, 24, 53.6, 6.9, 4.8, 1.35, alloy(ctx,24,53.6,6.9,4.8,false));
        // A front metal lip of the actual receiving ring diameter sits
        // over the socket entrance. Previously the 8.92-height flat face
        // stepped down under the 10.6-height stationary rim by .84 per side.
        shape(ctx,32.78,matingRimTop,machiningMouthX-32.78,matingRimHeight,.22,"#251e2c");
        ctx.beginPath();
        ctx.moveTo(machiningMouthX,matingMetalTop);
        ctx.lineTo(machiningMouthX,matingMetalTop+matingMetalHeight);
        ctx.lineTo(32.86,matingMetalTop+matingMetalHeight);
        ctx.quadraticCurveTo(32.36,60.46,30.45,60.46);
        ctx.bezierCurveTo(28.82,60.42,28.16,59.27,28.16,58.05);
        ctx.lineTo(28.16,53.95);
        ctx.bezierCurveTo(28.16,52.73,28.82,51.58,30.45,51.54);
        ctx.quadraticCurveTo(32.36,51.54,32.86,matingMetalTop);
        ctx.closePath();
        ctx.fillStyle = alloy(ctx,28.16,matingMetalTop,5.84,matingMetalHeight,false);
        ctx.fill();
        shape(ctx, 30.22,52.04,2.27,7.92,.42,"#978e9f");
        for (let i = 0; i < 3; ++i) {
            const x = 30.39+.69*i;
            ctx.beginPath();
            ctx.moveTo(x,53.03 + (1-collarPhase)*.65);
            ctx.lineTo(x+.44*collarPhase,59.03-(1-collarPhase)*.65);
            ctx.strokeStyle = i % 2 ? "#d2cbd8" : "#5c5367";
            ctx.lineWidth = .37;
            ctx.stroke();
        }
        shape(ctx, 33.38,matingMetalTop+.2,.62,matingMetalHeight-.4,.15,"#d6d0db");
        // A machined index mark turns with the collar, not the mast.
        shape(ctx, 30.35+1.48*collarPhase,52.20+1.3*(1-collarPhase),.65,1.35,.17,"#302539");
        ctx.restore();
    }

    function tube(ctx,top,bottom,w) {
        const x = (width-w)/2;
        shape(ctx,x,top,w,bottom-top,Math.min(.68,w/3),
              alloy(ctx,x,top,w,bottom-top,true));
        shape(ctx,x+.12,top+.26,w-.24,.34,.13,"#878093");
    }

    function mast(ctx) {
        const y = Math.max(1, Math.min(14, headY));
        const innerJoin = 16+(y-1)*.43;
        const middleJoin = 24+(y-1)*.19;
        tube(ctx,y+2.2,innerJoin+1.2,1.75);
        tube(ctx,innerJoin-1,middleJoin+1.25,2.65);
        tube(ctx,middleJoin-1,31,3.65);
        shape(ctx,(width-5.8)/2,y,5.8,1.9,.88,alloy(ctx,0,y,0,1.9,false));
        shape(ctx,(width-2.62)/2,y+1.52,2.62,1.35,.39,"#a9a0b0");
        tube(ctx,43.4,height,4.55);

        // The grip is one molded shape. Its flared lip and carved lines do not
        // add rings outside the profile or interrupt the continuous sidewall.
        const mold = ctx.createLinearGradient(.66,0,width-.66,0);
        // Match the current molded cable overgrip palette.
        mold.addColorStop(0,"#16051F");
        mold.addColorStop(.28,"#30153E");
        mold.addColorStop(.64,"#472B56");
        mold.addColorStop(1,"#16051F");
        const c = width/2;
        ctx.beginPath();
        ctx.moveTo(c-1.82,29.93);
        ctx.quadraticCurveTo(c-2.03,30.02,c-2.12,31.32);
        ctx.bezierCurveTo(c-2.24,34,c-2.61,37.8,c-2.64,41.2);
        ctx.lineTo(c+2.64,41.2);
        ctx.bezierCurveTo(c+2.61,37.8,c+2.24,34,c+2.12,31.32);
        ctx.quadraticCurveTo(c+2.03,30.02,c+1.82,29.93);
        ctx.closePath();
        ctx.fillStyle = mold;
        ctx.fill();
        for (let i = 0; i < 3; ++i) {
            const lineY = 33.22 + i*1.7;
            const half = 1.90 + i*.12;
            shape(ctx,c-half,lineY,2*half,.43,.19,"#16051F");
            shape(ctx,c-half+.28,lineY+.44,2*half-.56,.24,.11,"#79637F");
        }
        // Distinct rear band, almost flush with the sleeve it meets.
        const gripBand = ctx.createLinearGradient(c-2.57,0,c+2.57,0);
        gripBand.addColorStop(0,"#16051F");
        gripBand.addColorStop(.28,"#30153E");
        gripBand.addColorStop(.77,"#472B56");
        gripBand.addColorStop(1,"#16051F");
        ctx.beginPath();
        ctx.moveTo(c-2.22,40.6); ctx.lineTo(c+2.22,40.6);
        ctx.lineTo(c+2.57,44.4); ctx.lineTo(c-2.57,44.4);
        ctx.closePath(); ctx.fillStyle = gripBand; ctx.fill();
        shape(ctx,c-2.03,40.8,4.06,.41,.15,"#55495f");
        shape(ctx,c-2.11,43.62,4.22,.34,.13,"#393143");
    }

    Canvas {
        id: inkCanvas
        // Preserve the 40×64 mechanical coordinates but raster the tiny
        // machining lines at 3× before the final scale / hinge transform.
        width: hardware.width * hardware.renderDensity
        height: hardware.height * hardware.renderDensity
        transformOrigin: Item.TopLeft
        scale: 1 / hardware.renderDensity
        antialiasing: true
        onAvailableChanged: if (available) requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            ctx.clearRect(0,0,width,height);
            ctx.scale(hardware.renderDensity,hardware.renderDensity);
            if (hardware.part === "fixed") hardware.fixedPort(ctx);
            else if (hardware.part === "plug") hardware.plug(ctx);
            else if (hardware.part === "shaft") hardware.mast(ctx);
        }
    }
}
