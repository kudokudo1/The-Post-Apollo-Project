import QtQuick
import Quickshell
import "widgets"
import "components"
ShellRoot {
    id: witness
    property int phase: 0
    property int ticks: 0
    property bool saving: false
    MediaDeckW {
        id: deck
        menuOpen: true
        selectedOutput: Quickshell.screens[0]
        panelLeftMargin: 255
        panelWidth: Number(Quickshell.env("PA_OPTICAL_WIDTH"))
        splitHifiPlayers: false
        anchors.top: true
        anchors.left: true
        sideMixerOpen: true
        opticalOpen: true
        opticalDiscKind: "cd"
    }
    function fail(m) { console.error("OPTICAL_FACE_SPACING_FAIL", m); Qt.exit(1); }
    function find(parent,name) {
        if(!parent) return null;
        if(parent.objectName===name) return parent;
        for(const item of parent.children ?? []) { const hit=find(item,name); if(hit) return hit; }
        return null;
    }
    function rect(item,face) {
        const p=item.mapToItem(face,0,0), q=item.mapToItem(face,item.width,item.height);
        return Qt.rect(p.x,p.y,q.x-p.x,q.y-p.y);
    }
    function overlaps(a,b) {return a.x<b.x+b.width && a.x+a.width>b.x && a.y<b.y+b.height && a.y+a.height>b.y;}
    function within(a,face) {return a.x>=-.1 && a.y>=-.1 && a.x+a.width<=face.width+.1 && a.y+a.height<=face.height+.1;}
    Timer {
        running:true; repeat:true; interval:145
        onTriggered: {
            if(witness.saving) return;
            if(++witness.ticks>80) return witness.fail("timed out");
            const face=witness.find(deck.contentItem,"mediaDeckOpticalSidecarHousing");
            const spin=deck.opticalSpindleSeat;
            if(!face?.opticalControlsReady || !spin || !deck.opticalOpen) return;
            if(!deck.opticalBlankDisc) {
                deck.opticalBlankDisc={kind:"data-cdr",caption:"DATA CD-R",diameter:spin.fullDiameter,
                    artwork:Quickshell.shellPath("assets/media/data-cdr-blank.svg")};
                return;
            }
            const pad=witness.find(face,"mediaDeckOpticalNumpad"), enter=witness.find(face,"mediaDeckOpticalNumpadEnter");
            const t=witness.find(face,"mediaDeckOpticalNumpadKeyT"), cue=witness.find(face,"mediaDeckOpticalCueBank");
            const sw=witness.find(face,"mediaDeckOpticalUnassignedSwitch");
            const meter=witness.find(face,"mediaDeckOpticalStereoMeter");
            const readout=witness.find(face,"mediaDeckOpticalReadout"),
                main=witness.find(face,"mediaDeckOpticalMainDisplay"), secondary=witness.find(face,"mediaDeckOpticalSecondaryDisplay"),
                level=witness.find(face,"mediaDeckOpticalLineLevelDisplay");
            const legends=["MainDisplay","Varispeed","LineLevel"].map(k=>witness.find(face,"mediaDeckOptical"+k+"Legend"));
            const seven=witness.find(face,"mediaDeckOpticalNumpadKey7"), nine=witness.find(face,"mediaDeckOpticalNumpadKey9");
            const keys=["rewind5","forward5","stop","toggle"].map(key=>witness.find(face,"mediaDeckOpticalFaceKey_"+key));
            if(!pad||!enter||!t||!cue||!sw||!meter||!readout||!main||!secondary||!level||legends.some(k=>!k)||!seven||!nine||keys.some(key=>!key)) return;
            const glyphs=keys.map(k=>witness.find(k,"mediaDeckPx9TransportGlyph"));
            const expectedInks=[Colors.white,Colors.green,Colors.red,Colors.omnitrix];
            if(glyphs.some((g,i)=>!g || g.symbol!==["rewind","forward","stop","play"][i]
                     || !Qt.colorEqual(keys[i].transportInk,expectedInks[i]) || !Qt.colorEqual(g.ink,Colors.black)
                     || keys[i].effectiveContentGlowOpacity!==0))
                return witness.fail("shared transport glyph/state unavailable");
            const shift=witness.find(deck.contentItem,"mediaDeckPx6ShiftKey");
            const digitKeys=["7","8","9","4","5","6","1","2","3","T","O","C"].map(k=>witness.find(pad,"mediaDeckOpticalNumpadKey"+k));
            if(!shift||digitKeys.some(k=>!k)) return witness.fail("Shift material witness unavailable");
            if(!Qt.colorEqual(pad.capMaterial.base,shift.compactCapColor) || !pad.capMaterial.brushedMetal
                || !witness.find(shift,"mediaDeckTransportBrushedCap")
                || [keys[0],keys[1],enter,...digitKeys].some(k=>!witness.find(k,"mediaDeckActionBrushedCap")
                    || !Qt.colorEqual(k.plasticMaterial.base,shift.compactCapColor))
                || keys.slice(2).some(k=>k.plasticMaterial.brushedMetal))
                return witness.fail("exact shared Shift cap material "+JSON.stringify([String(pad.capMaterial.base),String(shift.compactCapColor)]));
            const capWidth=(pad.width-12)/3, size=pad.physicalDigitSize;
            if(Math.abs(pad.columnSpread-3)>.1
                || digitKeys.some((k,i)=>{
                    const r=witness.rect(k,face),c=i%3,row=Math.floor(i/3);
                    return Math.abs(r.x-(pad.x+4+c*(capWidth+2)+(capWidth-size)/2-pad.columnSpread*(2-c)/2))>.2
                        || Math.abs(r.y-(pad.y+4+row*(size+2)))>.2
                        || Math.abs(r.width-size)>.2 ||Math.abs(r.height-size)>.2;
                })) return witness.fail("numeric column displacement/size/row changed");
            const light=witness.find(face,"mediaDeckOpticalDiscLight"),
                upper=witness.find(face,"mediaDeckOpticalUpperFingerPocket"),
                lower=witness.find(face,"mediaDeckOpticalLowerFingerPocket");
            if (!light?.item || !upper || !lower) return;
            if (!light.active || Math.abs(light.rotation+spin.displayedAngle)>.001
                || Math.abs(light.width-spin.seatedDiscRect.width)>.001
                || [upper,lower].some(p=>Math.abs(p.width-spin.fullDiameter*.202)>.001 || p.height!==p.width))
                return witness.fail("stationary lighting or existing recess geometry");
            // Private synthetic art, no motor command: counter-rotation must
            // hold when authored rotor art is turned by its display angle.
            const originalSpin=spin.spindleAngle;
            spin.spindleAngle=originalSpin+30;
            if(Math.abs(light.rotation+spin.displayedAngle)>.001)
                return witness.fail("disc lighting rotates with label");
            spin.spindleAngle=originalSpin;
            const transport=keys.map(key=>witness.rect(key,face));
            if(!transport.every(a=>witness.within(a,face))) return witness.fail("transport left face");
            const bottomGap=face.height-transport[0].y-transport[0].height;
            if(bottomGap<3.9||bottomGap>keys[0].width+4.1) return witness.fail("wrong transport lift");
            const mediaBottom=spin.y+spin.spindleCenter.y+spin.fullDiameter*(spin.fitsVoicePostcard(spin.fullDiameter*1.27)?.635:.5);
            if(bottomGap>4.1 && transport[0].y<mediaBottom+1.9) return witness.fail("lift crosses media envelope");
            if(pad.visible) {
                const e=witness.rect(enter,face), key=witness.rect(t,face);
                if(!witness.within(e,face)||Math.abs(e.x-key.x)>.1||Math.abs(e.y-key.y-key.height-2-pad.enterDrop)>.75
                        ||transport.some(a=>witness.overlaps(a,e))) return witness.fail("Enter clearance/alignment " + JSON.stringify([e,key,pad.enterDrop,face.width,face.height,transport]));
            }
            if(!readout.visible || !main.visible || !secondary.visible || !level.visible || !cue.visible || !pad.visible)
                return witness.fail("reference control rows missing at normal width");
            const readRect=witness.rect(readout,face), mainRect=witness.rect(main,face), secRect=witness.rect(secondary,face);
            const levelRect=witness.rect(level,face);
            if (!witness.within(levelRect,face) || witness.overlaps(mainRect,levelRect) || witness.overlaps(secRect,levelRect)
                || secondary.powered || level.powered || !main.powered
                || legends.map(k=>k.text).join("|")!=="TRACK  INDEX  MIN  SEC|VARISPEED|LINE LEVEL"
                || legends.some((k,i)=> !k.visible || k.parent!==readout
                    || witness.overlaps(witness.rect(k,face),[mainRect,secRect,levelRect][i])))
                return witness.fail("external legend/three distinct screen apertures");
            const first=witness.rect(seven,face), last=witness.rect(nine,face);
            const keySpan=(last.x+last.width-first.x)/face.width;
            if (keySpan<.225 || keySpan>.255 || Math.abs(spin.fullDiameter/face.width-.675)>.02)
                return witness.fail("reference proportion mismatch "+JSON.stringify([keySpan,spin.fullDiameter,face.width]));
            if(!witness.within(readRect,face)||!witness.within(mainRect,face)||!witness.within(secRect,face)
                ||witness.overlaps(mainRect,secRect)||readRect.y<mediaBottom+3
                ||cue.y<readRect.y+readRect.height+3 || transport.some(a=>witness.overlaps(a,readRect))
                ||readout.statusText!=="DATA CD-R / NO PLAYBACK" || readout.timeText!=="" || readout.trackText!=="")
                return witness.fail("actual recessed display fit/owner status "+JSON.stringify([readRect,mainRect,secRect,readout.statusText]));
            if(cue.visible) {
                const extra=["mediaDeckOpticalCueKey1","mediaDeckOpticalCueKey2","mediaDeckOpticalCueKey3","mediaDeckOpticalCueDial0","mediaDeckOpticalCueDial1"].map(name=>witness.find(cue,name));
                if(extra.some(item=>!item||item.enabled)||!extra.every(item=>witness.within(witness.rect(item,face),face))
                    ||extra.some(item=>transport.some(a=>witness.overlaps(a,witness.rect(item,face))))
                    ||(pad.visible&&extra.some(item=>witness.overlaps(witness.rect(item,face),witness.rect(enter,face))))
                    ||[0,1,2].some(i=>witness.find(extra[i],"mediaDeckOpticalCueNumber")?.text!==String(i+1))
                    ||!witness.find(extra[3],"mediaDeckKeyboardDialProudCap")
                    ||!witness.find(extra[3],"mediaDeckOpticalDialInsetMetal")
                    ||!witness.find(extra[4],"mediaDeckOpticalDialInsetMetal")) return witness.fail("cue control fit or authority");
            }
            if(!cue.layout.aligned || !sw.visible || sw.width<=sw.height || !meter.visible || meter.measured)
                return witness.fail("reference switch/meter/aligned row not available");
            const cueRects=["mediaDeckOpticalCueKey1","mediaDeckOpticalCueKey2","mediaDeckOpticalCueKey3","mediaDeckOpticalCueDial0","mediaDeckOpticalCueDial1"].map(n=>witness.rect(witness.find(cue,n),face));
            const swRect=witness.rect(sw,face), eRect=witness.rect(enter,face), mRect=witness.rect(meter,face);
            const cx=spin.x+spin.spindleCenter.x, cy=spin.y+spin.spindleCenter.y;
            if (transport.some((r,i)=>Math.abs(r.x-cueRects[i+1].x)>.1 || Math.abs(r.width-cueRects[i+1].width)>.1)
              || Math.abs(swRect.x+swRect.width/2-cueRects[0].x-cueRects[0].width/2)>.2
              || Math.abs(eRect.y+eRect.height/2-cueRects[0].y-cueRects[0].height/2)>.75
              || !witness.within(mRect,face)||witness.overlaps(mRect,readRect)
              ||Math.hypot(mRect.x-cx,mRect.y-cy)<spin.fullDiameter*1.27/2)
                return witness.fail("actual reference alignment/clearance "+JSON.stringify([cueRects,transport,swRect,eRect,mRect,cx,cy]));
            if(sw.visible&&(sw.enabled||!witness.within(witness.rect(sw,face),face)||witness.rect(sw,face).x+witness.rect(sw,face).width>transport[0].x))
                return witness.fail("unassigned switch fit");
            console.info("OPTICAL_FACE_SPACING_GEOMETRY",JSON.stringify([deck.panelWidth,face.width,face.height,spin.fullDiameter,pad.visible,pad.enterDrop,pad.physicalDigitSize,bottomGap,cue.visible,cue.layout.size,sw.visible,keySpan,readRect,mainRect,secRect,spin.seatedDiscRect]));
            witness.saving=true;
            if(!face.grabToImage(image=>{
                if(!image.saveToFile(Quickshell.env("PA_OPTICAL_CAPTURE")+"/face-"+deck.panelWidth+".png")) return witness.fail("image save");
                console.info("OPTICAL_FACE_SPACING_PASS",deck.panelWidth);
                Qt.exit(0);
            })) return witness.fail("image capture");
        }
    }
}
