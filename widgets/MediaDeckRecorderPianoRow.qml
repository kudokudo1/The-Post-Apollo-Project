import QtQuick
import QtMultimedia
import "../components"

Row {
    id: controls
    property var transport: null
    property var miniDisc: null
    property bool specialMediaConflict: false
    property bool shiftHeld: false
    readonly property bool trashEligible: !specialMediaConflict && !miniDiscOwnsKeys
        && transport?.canTrashBrowserSelection === true && !!transport?.trashSelectionIdentity
    readonly property bool trashArmed: trashEligible && (shiftHeld || transportKeys.itemAt(2)?.heldModifiers === Qt.ShiftModifier)
    readonly property bool miniDiscOwnsKeys: !specialMediaConflict
        && !transport?.physicalTop && miniDisc?.hasCart === true
    property color capColor: Colors.black
    property real panelFaceHeight: height
    readonly property bool transportKeyPressed: {
        for (let i = 0; i < transportKeys.count; ++i)
            if (transportKeys.itemAt(i)?.pressed) return true;
        return false;
    }
    objectName: "mediaDeckRecorderPianoRow"
    anchors.fill: parent
    spacing: 0
    readonly property int slotWidth: Math.floor(width / 4) + 2
    Repeater {
        id: transportKeys
        model: ["record", "play", "stop"]
        DeckButton {
            id: key
            required property string modelData
            readonly property string action: modelData === "play"
                && (controls.miniDiscOwnsKeys ? controls.miniDisc.playing : (controls.transport?.playing || (controls.transport?.recording && !controls.transport?.capturePaused)))
                ? "pause" : modelData
            readonly property bool recordInk: modelData === "record"
                && (pressed || (controls.miniDiscOwnsKeys ? controls.miniDisc.recording
                    : controls.transport?.recording && !controls.transport?.capturePaused))
            objectName: "mediaDeckRecorderTransport_" + modelData
            width: controls.slotWidth
            height: controls.height
            accessibleLabel: controls.specialMediaConflict
                ? "Remove either "+controls.miniDisc.mediaBrand+" or "+(controls.transport?.encodedDiscMode ? controls.transport.typedDiscLabel+" disc" : controls.transport?.oggDiscMode ? "Ogg disc" : "Voice-O-Graph")+" to choose a recorder"
                : modelData === "record" && controls.transport?.recordPort?.domeBlockReason
                ? controls.transport.recordPort.domeBlockReason
                : controls.miniDiscOwnsKeys
                ? (modelData === "record" ? (controls.miniDisc.dataPlayBlank ? "Record AAC onto seated blank DataPlay"
                    : controls.miniDisc.hasDataPlay ? "Recorded DataPlay / playback only"
                    : "Record onto the seated blank MiniDisc") : action+" "+controls.miniDisc.mediaBrand)
                : modelData === "record" ? (controls.transport?.voiceDiscMode
                ? "Record Opus onto the loaded Voice-O-Graph"
                : controls.transport?.oggDiscMode ? "Record Vorbis onto the seated Ogg disc"
                : controls.transport?.encodedDiscMode ? "Record "+controls.transport.typedDiscLabel+" onto seated disc"
                : controls.transport?.recordPort?.recordSource === "mic"
                ? "Record a microphone take" : "Record Hi-Fi playback")
                : action === "pause" ? "Pause recorder"
                : modelData === "play" ? "Play or resume recording"
                : controls.trashEligible ? "Stop recorder; hold Shift to move selected take to Trash" : "Stop recorder"
            available: !controls.specialMediaConflict && (controls.miniDiscOwnsKeys
                ? (action==="record" ? controls.miniDisc.canRecord()
                    : action==="play" ? controls.miniDisc.canPlay()
                    : action==="pause" ? controls.miniDisc.playing
                    : action==="stop" && (controls.miniDisc.playing || controls.miniDisc.paused || controls.miniDisc.recording))
                : controls.transport?.canAct(action) === true || (action === "stop" && controls.trashEligible))
            enabled: available
            pinActivation: true
            shiftActivationEnabled: modelData === "stop" && controls.trashEligible
            activationContext: available ? Object.freeze({
                command:action, cartridge:controls.miniDiscOwnsKeys ? controls.miniDisc.loaded : null, port:controls.transport?.recordPort, take:String(controls.transport?.take),
                recordSource: action === "record" ? controls.transport?.recordPort?.recordSource : null,
                recordSerial: action === "record" && controls.transport?.recordPort?.recordSource === "hi-fi"
                    ? controls.transport?.recordPort.sourceSerial : null,
                patchTicket:action === "record" ? controls.transport?.recordPort?.patchTicket : null,
                recording:controls.transport?.recording, paused:controls.transport?.capturePaused,
                replay:controls.transport?.pianoPlaybackState, browser:controls.transport?.takeBrowserOpen,
                browserSelection:controls.transport?.browserSelection,
                trashIdentity: controls.transport?.trashSelectionIdentity,
                physicalTop:controls.transport?.physicalTop,
                voiceBlank:controls.transport?.voiceRecordClaim,
                voiceCapture:controls.transport?.capturedVoiceClaim,
                voicePlayback:controls.transport?.voicePlaybackReceipt,
                oggBlank:controls.transport?.oggRecordClaim,
                oggCapture:controls.transport?.capturedOggClaim,
                oggPlayback:controls.transport?.oggPlaybackReceipt,
                encodedBlank:controls.transport?.encodedRecordClaim,
                encodedCapture:controls.transport?.capturedEncodedClaim,
                encodedPlayback:controls.transport?.encodedPlaybackReceipt,
                dataPlayCapture:controls.transport?.recordPort?.capturedDataPlayBlank
            }) : null
            onShiftContextTriggered: context => {
                if (!context || context !== activationContext || context.command !== "stop" || context.cartridge
                        || !controls.trashEligible || context.port !== controls.transport?.recordPort) return;
                controls.transport?.issueBrowserTrash(context.browserSelection, context.trashIdentity);
            }
            onContextTriggered: context => {
                if (!context || context !== activationContext) return;
                if (context.cartridge) {
                    if (controls.miniDisc?.loaded!==context.cartridge) return;
                    if (context.command==="record") controls.miniDisc.record();
                    else if (context.command==="play") controls.miniDisc.play();
                    else if (context.command==="pause") controls.miniDisc.pause();
                    else if (context.command==="stop") {
                        if (controls.miniDisc.recording) controls.miniDisc.finishRecord();
                        else controls.miniDisc.stop();
                    }
                    return;
                }
                if (!controls.miniDiscOwnsKeys) controls.transport?.issue(context.command);
            }
            alternateFace: Component {
                Item {
                    anchors.fill: parent
                    Canvas {
                        id: cap
                        objectName: "mediaDeckRecorderPianoCap"
                        anchors.fill: parent
                        readonly property bool cutCorner: key.modelData === "record"
                        readonly property bool sunk: key.pressed || key.recordInk
                        readonly property bool recordInk: key.recordInk
                        readonly property bool lit: key.hovered
                        readonly property int topCut: sunk ? 8 : 5
                        readonly property int rightCut: 4
                        readonly property int shadowTailLength: 10
                        readonly property int leftEdgeInset: cutCorner ? 1 : 0
                        readonly property color housingInk: controls.capColor
                        readonly property real faceHeight: controls.panelFaceHeight
                        onHousingInkChanged: requestPaint()
                        onFaceHeightChanged: requestPaint()
                        onAvailableChanged: if (available) requestPaint()
                        onSunkChanged: requestPaint()
                        onRecordInkChanged: requestPaint()
                        onLitChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()
                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.reset();
                            const w = width, h = height;
                            if (w < 7 || h < 12) return;
                            function face(top, left, right) {
                                ctx.beginPath();
                                ctx.moveTo(left, top);
                                ctx.lineTo(w - right, top);
                                ctx.lineTo(w - right, h);
                                if (cutCorner) {
                                    ctx.lineTo(10 + left, h);
                                    ctx.lineTo(left, h - 10 - left);
                                } else {
                                    ctx.lineTo(left, h);
                                }
                                ctx.closePath();
                            }
                            // Dark cut along the top and right of each
                            // inset key, not a tint on the plastic cap.
                            face(0, leftEdgeInset, 0);
                            const falloff = h - shadowTailLength;
                            const lighterTail = (falloff + 3) / h;
                            const well = ctx.createLinearGradient(0, 0, 0, h);
                            well.addColorStop(0, Qt.darker(housingInk, 1.22));
                            well.addColorStop(0.018, "#09050d");
                            well.addColorStop(falloff / h, "#0b0611");
                            // Open out to the underlying brushed housing,
                            // leaving a much lighter cast at the key tips.
                            well.addColorStop(lighterTail, "rgba(10,5,15,0.38)");
                            well.addColorStop(1, "rgba(10,5,15,0.10)");
                            ctx.fillStyle = well;
                            ctx.fill();

                            face(topCut, leftEdgeInset, rightCut);
                            ctx.save();
                            ctx.clip();
                            // Keep the original keys' vertical sheen
                            // and fine horizontal brush pattern. Only
                            // the underlying color comes from the body.
                            const metal = recordInk
                                ? Qt.tint(Qt.darker(housingInk, 1.16), Qt.alpha(Colors.yellow, .88))
                                : Qt.darker(housingInk, 1.16);
                            function shine(amount) {
                                return Qt.tint(metal, Qt.rgba(0.66, 0.59, 0.72, amount));
                            }
                            const g = ctx.createLinearGradient(0, topCut, w * 0.30, h);
                            g.addColorStop(0, shine(sunk ? 0.05 : lit ? 0.18 : 0.13));
                            g.addColorStop(0.15, shine(sunk ? 0.02 : 0.07));
                            g.addColorStop(0.82, shine(sunk ? 0 : 0.03));
                            g.addColorStop(1, shine(sunk ? 0.02 : 0.09));
                            ctx.fillStyle = g;
                            ctx.fillRect(0, topCut, w, h - topCut);
                            // Light rolls down into the key rather than
                            // tracing a flat stroke along the outer cut.
                            const roll = ctx.createLinearGradient(0, topCut, 0, topCut + 11);
                            roll.addColorStop(0, "rgba(12,6,17,0.42)");
                            roll.addColorStop(0.17, Qt.rgba(0.83, 0.74, 0.89, sunk ? 0.16 : lit ? 0.47 : 0.35));
                            roll.addColorStop(0.40, Qt.rgba(0.74, 0.64, 0.82, sunk ? 0.07 : 0.13));
                            roll.addColorStop(0.72, "rgba(16,8,21,0.19)");
                            roll.addColorStop(1, "transparent");
                            ctx.fillStyle = roll;
                            ctx.fillRect(0, topCut, w - rightCut, 11);

                            for (let row = topCut + 2; row < h - 1; row += 2) {
                                ctx.fillStyle = Qt.rgba(0.94, 0.92, 1, (row * 17 % 43) / 650);
                                ctx.fillRect(1, row, w - rightCut - 1, 1);
                            }
                            if (sunk) {
                                ctx.fillStyle = recordInk ? "rgba(0,0,0,0.08)" : "rgba(0,0,0,0.24)";
                                ctx.fillRect(0, topCut, w, h - topCut);
                            }
                            ctx.restore();
                            ctx.lineWidth = 1;
                            // Keep the top lip quiet; cut the right edge
                            // sharply with a bright chamfer against a dark wall.
                            const bevelInk = recordInk ? Colors.red : sunk ? "#544360" : lit ? "#a08cb0" : "#82718e";
                            const bevel = ctx.createLinearGradient(0, 0, 0, h);
                            bevel.addColorStop(0, bevelInk);
                            bevel.addColorStop(falloff/h, bevelInk);
                            bevel.addColorStop(lighterTail, Qt.alpha(bevelInk, 0.49));
                            bevel.addColorStop(1, Qt.alpha(bevelInk, 0.26));
                            if (recordInk) {
                                // Keep the red only near the edge like the
                                // panel latches: yellow still owns the face.
                                ctx.beginPath();
                                ctx.moveTo(leftEdgeInset + 1, topCut + 1);
                                ctx.lineTo(w - rightCut - 1, topCut + 1);
                                ctx.lineTo(w - rightCut - 1, h - 3);
                                for (const band of [[6,.045], [3,.12], [1,.7]]) {
                                    ctx.lineWidth = band[0];
                                    ctx.strokeStyle = Qt.alpha(Colors.red, band[1]);
                                    ctx.stroke();
                                }
                                ctx.lineWidth = 1;
                            }
                            ctx.strokeStyle = bevel;
                            ctx.beginPath();
                            ctx.moveTo(w - rightCut - 0.5, topCut + 0.5);
                            ctx.lineTo(w - rightCut - 0.5, h - 0.5);
                            ctx.stroke();
                            const wall = ctx.createLinearGradient(0, 0, 0, h);
                            wall.addColorStop(0, "#08040c");
                            wall.addColorStop(falloff/h, "#08040c");
                            wall.addColorStop(lighterTail, "rgba(8,4,12,0.43)");
                            wall.addColorStop(1, "rgba(8,4,12,0.15)");
                            ctx.strokeStyle = wall;
                            ctx.beginPath();
                            ctx.moveTo(w - rightCut + 0.5, topCut + 1);
                            ctx.lineTo(w - rightCut + 0.5, h - 0.5);
                            ctx.stroke();
                        }
                    }
                    MediaTransportGlyph {
                        objectName: "mediaDeckRecorderPianoGlyph_" + key.modelData
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: Math.round(parent.height * 0.21) + (key.pressed || key.recordInk ? 3 : 0)
                        width: Math.min(parent.width - 5, 18)
                        height: width
                        symbol: key.action
                        // Cut a dark wall into the brushed metal and catch
                        // reflected light on the lower lip, not over the ink.
                        engravedCut: key.recordInk ? "#351610" : "#09050d"
                        engravedDepth: 1.95
                        engravedLeftDepth: 0.90
                        engravedLip: key.recordInk ? Qt.alpha("#ffdfaa", 0.80) : Qt.alpha("#b3a1bf", 0.65)
                        ink: key.modelData === "record"
                            ? (key.recordInk ? Colors.red : "#ffc085") : "#c1b6ca"
                        opacity: key.available || controls.transport?.recording ? 1 : 0.76
                    }
                }
            }
        }
    }
    // Reserved width only: no extra key, focus target or input area.
    Item {
        objectName: "mediaDeckRecorderReservedKeySpace"
        width: Math.max(0, controls.width - 3 * controls.slotWidth)
        height: controls.height
    }
}
