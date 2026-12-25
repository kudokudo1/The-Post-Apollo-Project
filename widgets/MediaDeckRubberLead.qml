import QtQuick
import "../components"
import "MediaDeckElevationLighting.js" as Lighting
import "ApolloSongCordBodyWave.js" as BodyWave

Canvas {
    id: cable
    required property string run
    // Painting never owns pointer input or endpoint custody.
    property bool cordsVisible: true
    opacity: cordsVisible ? 1 : 0
    property color startGlow: "transparent"
    property color endGlow: "transparent"
    // +1 = the start head is held, -1 = the end head is held. Ordinary
    // per-port status colors do not opt into the long drag wash.
    property int heldEnd: 0
    onHeldEndChanged: if (visible) requestPaint()
    property bool traceMagenta: false
    onTraceMagentaChanged: if (visible) requestPaint()
    onStartGlowChanged: if (visible) requestPaint()
    onEndGlowChanged: if (visible) requestPaint()
    // Optional paint clips authored from the exact plug frame. They only
    // hide the arc where it would double back through its own overmold.
    property var startGrip: null
    property var endGrip: null
    // Absolute frame identities can change for every mounted instrument
    // during a rigid movement. Only the local clipping inputs can dirty
    // this texture; unused frame metadata never changes painted pixels.
    property string gripPaintKey: "[]"
    Binding {
        target: cable; property: "gripPaintKey"; delayed: true
        value: JSON.stringify([cable.gripClipKey(cable.startGrip),cable.gripClipKey(cable.endGrip)])
    }
    onGripPaintKeyChanged: if (visible) requestPaint()
    function gripClipKey(frame) {
        if (!frame?.front || !(frame.length>0 && frame.span>0)) return null;
        const shield=frame.previewRubberShield;
        return [frame.front.x-x,frame.front.y-y,frame.axis.x,frame.axis.y,
            frame.span,frame.length,frame.depth,frame.scale,
            shield ? [shield.near,shield.far,shield.half] : null];
    }
    property real endScale: 1
    property real startScale: 1
    property point pathShift: Qt.point(0, 0)
    onPathShiftChanged: requestPaint()
    property color cordRubberEdge: "#16051F"
    property color cordRubberLight: "#432354"
    property var cordRoundJacket: null // Paint-only cross-section, for opted-in cords.
    onCordRoundJacketChanged: requestPaint()
    property real cordStrandWidth: 3
    property var bodyWave: null
    property real bodyWaveStock: 0
    property var bodyWaveBounds: null
    property var bodyWaveBarrel: null
    property var baseSampleCache: null
    onBodyWaveChanged: if (visible) requestPaint()
    onBodyWaveStockChanged: if (bodyWave) requestPaint()
    onBodyWaveBoundsChanged: if (bodyWave) requestPaint()
    onBodyWaveBarrelChanged: if (bodyWave) requestPaint()
    // Optional seam-local cast from recessed hardware, not a cord fade.
    property bool castUnderShadow: false
    // 0 = ordinary contact; 1 = the explicitly higher work layer.
    property real shadowElevation: 0
    onCastUnderShadowChanged: requestPaint()
    onShadowElevationChanged: requestPaint()
    property rect contactShadowClip: Qt.rect(0, 0, 0, 0)
    onContactShadowClipChanged: requestPaint()
    property rect hiddenByCase: Qt.rect(0, 0, 0, 0)
    property real hiddenCaseCorner: 0
    property rect hiddenCaseAperture: Qt.rect(0, 0, 0, 0)
    property var extraPaintSolids: []
    property string panelShadowKey: "[]"
    onPanelShadowKeyChanged: if (visible) requestPaint()
    // Empty/off-crop solids may be reallocated on all cords when a panel
    // moves. Preserve the exact same punch-out geometry for intersecting
    // solids while excluding paint that cannot reach this canvas.
    function solidClipKey(face,corner,aperture) {
        if (!face || face.width<=0 || face.height<=0) return null;
        if (face.x+pathShift.x>=width+1 || face.y+pathShift.y>=height+1
                || face.x+face.width+pathShift.x<=-1 || face.y+face.height+pathShift.y<=-1) return null;
        const cut=aperture && aperture.width>0 && aperture.height>0
            ? [aperture.x,aperture.y,aperture.width,aperture.height] : null;
        return [face.x,face.y,face.width,face.height,corner,cut];
    }
    property string solidPaintKey: "[]"
    Binding {
        target: cable; property: "solidPaintKey"; delayed: true
        value: JSON.stringify([
            cable.solidClipKey(cable.hiddenByCase,cable.hiddenCaseCorner,cable.hiddenCaseAperture),
            ...cable.extraPaintSolids.map(s=>cable.solidClipKey(s.face,s.corner,null)).filter(s=>s!==null)])
    }
    onSolidPaintKeyChanged: if (visible) requestPaint()
    onStartScaleChanged: requestPaint()
    visible: !!run

    Path {
        id: route
        PathSvg { path: cable.run }
    }

    onRunChanged: requestPaint()
    onEndScaleChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onVisibleChanged: if (visible) requestPaint()
    onAvailableChanged: if (available) requestPaint()

    function rubberShade(profile) {
        const t = 1 - Math.abs(2 * profile - 1);
        const edge = cable.cordRubberEdge, light = cable.cordRubberLight;
        return Qt.rgba(edge.r + (light.r - edge.r) * t, edge.g + (light.g - edge.g) * t,
            edge.b + (light.b - edge.b) * t, 1);
    }

    function heldStrength(t) {
        // A readable center with a second, softer arrival at the far head.
        const near = 1 - t;
        return .18 + .82 * near * near * near + .33 * t * t * t * t;
    }

    onPaint: {
        const ctx = getContext("2d");
        ctx.reset();
        if (!visible || width <= 0 || height <= 0) return;
        ctx.translate(pathShift.x, pathShift.y);

        // Carry the plug's rubber cross-section along the path normal,
        // including at the folds, rather than painting a screen-space gradient.
        const steps = Math.max(96, Math.min(720, Math.ceil((width + height) / 4)));
        // Keep unchanged SVG sampling warm through wave-only paints. The
        // exact authoritative route remains the existing Path; only its
        // rendered sample centers can move, and all pigments follow them.
        if (!baseSampleCache || baseSampleCache.run!==run || baseSampleCache.steps!==steps) {
            const base = [];
            let length = 0;
            for (let n = 0; n <= steps; ++n) {
                const p = route.pointAtPercent(n / steps);
                if (base.length) {
                    const prev = base[base.length - 1];
                    const distance = Math.hypot(p.x - prev.x, p.y - prev.y);
                    if (distance < 0.001) continue;
                    length += distance;
                }
                base.push({x:p.x,y:p.y,distance:length});
            }
            baseSampleCache={run,steps,base,total:length};
        }
        const total=baseSampleCache.total;
        const samples=cable.bodyWave ? BodyWave.deform(baseSampleCache.base,total,
            cable.bodyWave,cable.bodyWaveStock,cable.bodyWaveBounds,cable.bodyWaveBarrel)
            : baseSampleCache.base;
        const last = samples.length - 1;
        if (last < 1) return;
        for (let n = 0; n <= last; ++n) {
            const p = samples[n];
            const a = samples[Math.max(0, n - 1)], b = samples[Math.min(last, n + 1)];
            const dx = b.x - a.x, dy = b.y - a.y;
            const length = Math.hypot(dx, dy) || 1;
            const t = 1 - Math.min(1, (total - p.distance) / 30);
            const strand = cable.cordStrandWidth * (startScale + (endScale - startScale) * t * t * (3 - 2 * t));
            p.nx = -dy / length * strand;
            p.ny = dx / length * strand;
        }

        function follow(offset, reverse, move) {
            for (let n = 0; n <= last; ++n) {
                const p = samples[reverse ? last - n : n];
                const x = p.x + offset * p.nx, y = p.y + offset * p.ny;
                if (move && n === 0) ctx.moveTo(x, y);
                else ctx.lineTo(x, y);
            }
        }
        function ribbon(low, high, pigment) {
            ctx.beginPath();
            follow(low, false, true);
            follow(high, true, false);
            ctx.closePath();
            ctx.fillStyle = pigment;
            ctx.fill();
        }
        const shadowClip = cable.contactShadowClip;
        if (castUnderShadow) {
            // Cast from the exact same live curve; use the existing sample
            // normals so the shadow never lags or detaches at bends.
            const light = Lighting.profile(cable.shadowElevation, 0, false);
            const scale = Math.max(.45, Math.min(1.2, (startScale + endScale) / 2));
            ctx.save();
            // Top-right fill casts a softer down-left edge.
            ctx.translate(light.dx * scale, light.dy * scale);
            const spill = 1.13 + light.spread * .05;
            ribbon(-spill, spill, Qt.alpha(Colors.dark, light.alpha * .33));
            ctx.restore();
            ctx.save();
            // Dominant front light keeps the dense contact nearly centered.
            ctx.translate(0, light.dy * .65 * scale);
            const contact = 1.06 + light.spread * .017;
            ribbon(-contact, contact, Qt.alpha(Colors.dark, light.alpha * .64));
            ctx.restore();
        } else if (shadowClip.width > 0 && shadowClip.height > 0) {
            ctx.save();
            ctx.beginPath();
            ctx.rect(shadowClip.x, shadowClip.y, shadowClip.width, shadowClip.height);
            ctx.clip();
            ctx.translate(0, 2);
            ribbon(-1.2, 1.2, Qt.rgba(32 / 255, 14 / 255, 41 / 255, 0.55));
            ctx.restore();
        }

        ribbon(-1, 1, cable.cordRubberEdge);
        if (cable.cordRoundJacket?.length) {
            // A second coat at the same footprint keeps the antialiased
            // edge carrying dark pigment, rather than showing a gray halo.
            ribbon(-1, 1, cable.cordRubberEdge);
            for (const layer of cable.cordRoundJacket)
                ribbon(-layer.extent,layer.extent,layer.ink);
        } else {
            for (let strand = -1; strand < 1; ++strand) {
                for (let band = 0; band < 6; ++band) {
                    const low = band / 6, high = (band + 1) / 6;
                    ribbon(strand + Math.max(0, low - 0.04), strand + high,
                        rubberShade((low + high) / 2));
                }
            }
        }

        // Receive a physical panel's ground cast only on existing cable ink.
        // Do this before active seam wash, so intentional signal/glow survives.
        // No shadow pixels are added outside the ribbon or inside a panel face
        // where the relative physical stacking is not witnessed.
        if (panelShadowKey !== "[]") {
            const casters=JSON.parse(panelShadowKey);
            ctx.save();
            ctx.beginPath(); follow(-1,false,true); follow(1,true,false); ctx.closePath(); ctx.clip();
            for (const caster of casters) {
                const [x,y,w,h]=caster.face, p=caster.profile;
                const l=x, t=y, r=x+w, b=y+h;
                ctx.save();
                if (caster.clip) { ctx.beginPath(); ctx.rect(...caster.clip); ctx.clip(); }
                // A conservative four-strip exterior: omit the panel's own
                // body even where the cord lies on top in a higher visual tier.
                const pad=caster.kind==="px0"?21:p.spread+Math.max(Math.abs(p.dx),Math.abs(p.dy))+1;
                ctx.beginPath();
                ctx.rect(l-pad,t-pad,w+2*pad,pad); ctx.rect(l-pad,b,w+2*pad,pad);
                ctx.rect(l-pad,t,pad,h); ctx.rect(r,t,pad,h); ctx.clip();
                if (caster.kind==="px0") {
                    // Match the long straight rails of the existing PX-0
                    // contact cast; skip ambiguous diagonal corner spill.
                    const c=Math.min(caster.corner,w/2,h/2), rise=Math.min(caster.rise,h-c);
                    const topFeather=caster.topFeather;
                    for (const [sx,sy,ex,ey,box,alpha] of [
                        [l,t,l,t-topFeather,[l+c,t-topFeather,w-2*c,topFeather],.24],
                        [l,b,l,b+20,[l+c,b,w-2*c,20],.67],
                        [l,t,l-17,t,[l-17,t+rise,17,h-rise-c],.43],
                        [r,t,r+9,t,[r,t+rise,9,h-rise-c],.39]]) {
                        const grad=ctx.createLinearGradient(sx,sy,ex,ey);
                        const peak=alpha*p.alpha/.58;
                        grad.addColorStop(0,Qt.alpha(Colors.dark,peak));
                        grad.addColorStop(.5,Qt.alpha(Colors.dark,peak*.5));
                        grad.addColorStop(1,Qt.alpha(Colors.dark,0));
                        ctx.fillStyle=grad; ctx.fillRect(...box);
                    }
                } else {
                    // The same eight profile layers as MediaDeckElevationShadow.
                    for (let i=8;i>0;--i) {
                        const u=i/8, d=p.spread*u;
                        const sx=x-d+p.dx, sy=y-d+p.dy, sw=w+2*d, sh=h+2*d;
                        const c=Math.min(9+.35*d,sw/2,sh/2);
                        ctx.beginPath(); ctx.moveTo(sx+c,sy); ctx.lineTo(sx+sw-c,sy);
                        ctx.lineTo(sx+sw,sy+c); ctx.lineTo(sx+sw,sy+sh-c);
                        ctx.lineTo(sx+sw-c,sy+sh); ctx.lineTo(sx+c,sy+sh);
                        ctx.lineTo(sx,sy+sh-c); ctx.lineTo(sx,sy+c); ctx.closePath();
                        const tone=ctx.createLinearGradient(0,sy,0,sy+sh), weight=p.alpha*(1.22-u)/4.2;
                        tone.addColorStop(0,Qt.alpha(Colors.dark,weight*.30));
                        tone.addColorStop(.42,Qt.alpha(Colors.dark,weight*.62));
                        tone.addColorStop(1,Qt.alpha(Colors.dark,weight));
                        ctx.fillStyle=tone; ctx.fill();
                    }
                }
                ctx.restore();
            }
            ctx.restore();
        }

        // Reuse the rubber cross-section and arc-length samples. At most
        // four small gradient ribbons per ordinary end; there is no idle
        // animation. The held wash samples the whole arc in the same paint.
        function spill(tint, scale, atStart, tracing = false, held = false) {
            if (tint.a <= 0 || Qt.colorEqual(tint, Colors.red) || Qt.colorEqual(tint, "red"))
                return;
            const reach = held ? total : tracing ? total / 2 : Math.min(total * .37, 34, 30 * scale);
            if (reach <= .1) return;
            function at(distance) {
                let lo = 0, hi = last;
                while (hi - lo > 1) {
                    const mid = (lo + hi) >> 1;
                    if (samples[mid].distance <= distance) lo = mid; else hi = mid;
                }
                const a = samples[lo], b = samples[hi];
                const f = Math.max(0, Math.min(1, (distance - a.distance) / (b.distance - a.distance)));
                return { x: a.x + (b.x - a.x) * f, y: a.y + (b.y - a.y) * f,
                    nx: a.nx + (b.nx - a.nx) * f, ny: a.ny + (b.ny - a.ny) * f, i: lo };
            }
            function edge(p, spread, move) {
                const x = p.x + p.nx * spread, y = p.y + p.ny * spread;
                if (move) ctx.moveTo(x, y); else ctx.lineTo(x, y);
            }
            function segment(a, b, spread, pigment) {
                ctx.beginPath();
                edge(a, -spread, true);
                for (let n = a.i + 1; n <= b.i; ++n) edge(samples[n], -spread, false);
                edge(b, -spread, false);
                edge(b, spread, false);
                for (let n = b.i; n > a.i; --n) edge(samples[n], spread, false);
                edge(a, spread, false);
                ctx.closePath();
                ctx.fillStyle = pigment;
                ctx.fill();
            }
            function strength(t) {
                const falloff = (1 - t) * (1 - t);
                return tint.a * (held ? cable.heldStrength(t) : tracing ? .33 + .67 * falloff : falloff);
            }
            const bands = held ? 10 : 4;
            for (let band = 0; band < bands; ++band) {
                const u = band / bands, v = (band + 1) / bands;
                const near = at(atStart ? reach * u : total - reach * u);
                const far = at(atStart ? reach * v : total - reach * v);
                if (Math.hypot(near.x - far.x, near.y - far.y) < .001) continue;
                const a = atStart ? near : far, b = atStart ? far : near;
                for (const [spread, alpha] of [[1.27, .13], [.90, .58]]) {
                    const wash = ctx.createLinearGradient(near.x, near.y, far.x, far.y);
                    wash.addColorStop(0, Qt.alpha(tint, alpha * strength(u)));
                    wash.addColorStop(1, Qt.alpha(tint, alpha * strength(v)));
                    segment(a, b, spread, wash);
                }
            }
        }
        if (heldEnd !== 0) {
            spill(Colors.magenta, 1, heldEnd > 0, false, true);
        } else if (traceMagenta) {
            // The same arc-length pigment spans the visible cable now;
            // both sides meet at a dim (but still magenta) center.
            spill(Colors.magenta, startScale, true, true);
            spill(Colors.magenta, endScale, false, true);
        } else {
            spill(startGlow, startScale, true);
            spill(endGlow, endScale, false);
        }

        function hideGrip(frame) {
            if (!frame || !frame.front || !(frame.length>0 && frame.span>0)) return;
            const p=frame.front, ax=frame.axis;
            const dx=ax.x,dy=ax.y, half=frame.span*.43;
            const shoulder=frame.length*.16, taper=frame.length*.63;
            // Stop short of the exact rear joining point, which must stay
            // welded to the exposed cord mouth rather than be clipped.
            const exit=Math.max(taper,frame.depth - .65*frame.scale);
            const vertex=(f,w)=>({x:p.x-cable.x+dx*f-dy*w,y:p.y-cable.y+dy*f+dx*w});
            const outline=[vertex(shoulder,half),vertex(taper,half),vertex(exit,half*.38),
                vertex(exit,-half*.38),vertex(taper,-half),vertex(shoulder,-half)];
            ctx.globalCompositeOperation="destination-out";
            ctx.fillStyle="white";
            ctx.beginPath();
            ctx.moveTo(outline[0].x,outline[0].y);
            for(let i=1;i<outline.length;i++)ctx.lineTo(outline[i].x,outline[i].y);
            ctx.closePath();
            ctx.fill();
            const shield=frame.previewRubberShield;
            if (shield) {
                const scale=frame.scale;
                const nose=[vertex(shield.near*scale,shield.half*scale),
                    vertex(shield.far*scale,shield.half*scale),
                    vertex(shield.far*scale,-shield.half*scale),
                    vertex(shield.near*scale,-shield.half*scale)];
                ctx.beginPath();
                ctx.moveTo(nose[0].x,nose[0].y);
                for(let i=1;i<nose.length;i++)ctx.lineTo(nose[i].x,nose[i].y);
                ctx.closePath();
                ctx.fill();
            }
            ctx.globalCompositeOperation="source-over";
        }
        hideGrip(startGrip);
        hideGrip(endGrip);

        function maskSolid(cut, corner, aperture) {
            if (!solidClipKey(cut,corner,aperture)) return;
            // This Canvas can be above the deck on a different Wayland layer.
            // Punch out the physical chamfered hull, not its transparent bounds.
            const l = cut.x, t = cut.y, r = l + cut.width, b = t + cut.height;
            const c = Math.max(0,Math.min(corner, cut.width / 2, cut.height / 2));
            const hl = Math.max(l, aperture.x), ht = Math.max(t, aperture.y);
            const hr = Math.min(r, aperture.x + aperture.width);
            const hb = Math.min(b, aperture.y + aperture.height);
            ctx.save();
            if (hr > hl && hb > ht) {
                // Clip the eraser to the parts of the hull around the void.
                // The four non-overlapping rects also work when the aperture
                // spans the complete width of the deck.
                ctx.beginPath();
                if (ht > t) ctx.rect(l,t,r-l,ht-t);
                if (hb < b) ctx.rect(l,hb,r-l,b-hb);
                if (hl > l) ctx.rect(l,ht,hl-l,hb-ht);
                if (hr < r) ctx.rect(hr,ht,r-hr,hb-ht);
                ctx.clip();
            }
            ctx.globalCompositeOperation = "destination-out";
            ctx.fillStyle = "white";
            ctx.beginPath();
            ctx.moveTo(l+c,t); ctx.lineTo(r-c,t); ctx.lineTo(r,t+c);
            ctx.lineTo(r,b-c); ctx.lineTo(r-c,b); ctx.lineTo(l+c,b);
            ctx.lineTo(l,b-c); ctx.lineTo(l,t+c); ctx.closePath();
            ctx.fill();
            ctx.restore();
        }
        // A floating panel has no transparent aperture. Mask its painted
        // face only; endpoint heads and input live in separate objects.
        for (const solid of extraPaintSolids)
            maskSolid(solid.face,solid.corner,Qt.rect(0,0,0,0));
        maskSolid(hiddenByCase,hiddenCaseCorner,hiddenCaseAperture);
    }
}