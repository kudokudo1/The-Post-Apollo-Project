import QtQuick
import QtQuick.Effects
import "../components"

// Paint-only source rehearsal of Mediaplayer's exact CAVA bar and wash blocks.
// The local sample array is not audio; the actual media module is not mounted.
Item {
    id:mediaDock
    objectName:"creationStationCavaSpecimen"
    property var levels:Array(20).fill(0)
    property string appearance:"playing"
    readonly property int barCount:20
    readonly property bool open:appearance==="open"
    readonly property bool mpdPlaying:appearance==="playing"
    readonly property color artworkAccentColor:open?Colors.magenta:mpdPlaying?Colors.cyan:Colors.orange
    readonly property real contentGlowRadius:14
    readonly property real softGlowSpread:3
    readonly property real softGlowOpacity:.86
    implicitWidth:185;implicitHeight:54;width:implicitWidth;height:implicitHeight
    readonly property Gradient cavaVerticalGradient: Gradient {
        orientation: Gradient.Vertical
        GradientStop {
            position: 0.0
            color: mediaDock.open ? Colors.magenta
                : (mediaDock.mpdPlaying ? Colors.magenta : Colors.red)
        }
        GradientStop {
            position: 0.5
            color: mediaDock.open ? Colors.magenta
                : (mediaDock.mpdPlaying ? Colors.blue : Colors.orange)
        }
        GradientStop {
            position: 1.0
            color: mediaDock.open ? Colors.magenta
                : (mediaDock.mpdPlaying ? Colors.cyan : Colors.yellow)
        }
    }
    readonly property real cavaAmbientTargetHeight: {
        const peaks = levels.slice().sort(function(a, b) { return b - a; });
        const upperAverage = (Number(peaks[0] || 0)
                            + Number(peaks[1] || 0)
                            + Number(peaks[2] || 0)
                            + Number(peaks[3] || 0)) / 4;
        return Math.max(14, Math.min(34, Math.round(12 + upperAverage * 27 / 7)));
    }
        Item {
            id: spectrum
            width: mediaDock.barCount * 5 + (mediaDock.barCount - 1) * 2
            height: 28
            anchors.centerIn: parent

            // Faint wash follows the broad spectrum envelope, not each bar.
            // Extra height padding and a slower transition keep it loose.
            // Only this one rounded geometry animates; no CAVA texture sample.
            RectangularShadow {
                id: cavaAmbientWash
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: -2
                // Keep the full bar range within the flatter center of
                // this blurred wash. Its feathered edges extend outside
                // BOTH spectrum ends by the blur radius + a small shoulder,
                // so neither edge loses ambient light. Width still follows
                // barCount via spectrum.width, without sampling moving bars.
                width: Math.max(0, spectrum.width
                    + 2 * (mediaDock.contentGlowRadius + 4 + mediaDock.softGlowSpread))
                height: mediaDock.cavaAmbientTargetHeight
                radius: height / 2
                blur: mediaDock.contentGlowRadius + 4
                spread: 0
                color: mediaDock.artworkAccentColor
                // Keep the existing closed-state wash, but when Hi-Fi opens
                // match the three static glyph auras' canonical open glow.
                // One existing shadow, no extra rendering effects or timers.
                opacity: mediaDock.open ? mediaDock.softGlowOpacity : 0.30
                z: -1

                Behavior on height {
                    NumberAnimation {
                        duration: 180
                        easing.type: Easing.OutQuad
                    }
                }
            }

            Row {
                anchors.fill: parent
                spacing: 2

                Repeater {
                    model: mediaDock.barCount

                    Item {
                        width: 5
                        height: spectrum.height

                        // One scalar per bar, updated from CAVA's already
                        // deduplicated 0–7 levels (15 FPS maximum). No new
                        // animation, shader, texture sampling or CAVA process.
                        readonly property real glowActivity: Math.max(0, Math.min(1,
                            Number(mediaDock.levels[index] || 0) / 7))

                        // Reveal a full-spectrum-height gradient from the
                        // bottom: low activity stays near cyan/yellow, and
                        // only taller bars reach blue/orange then magenta/red.
                        // Avoid stretching the entire palette into each
                        // short bar. Preserve both existing geometry halos.
                        Item {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: -3
                            width: parent.width + 8
                            height: cavaBar.height + 6
                            clip: true

                            Rectangle {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                height: spectrum.height + 6
                                radius: 0
                                gradient: mediaDock.cavaVerticalGradient
                                opacity: 0.30 + 0.24 * parent.parent.glowActivity
                            }
                        }

                        Item {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: -1
                            width: parent.width + 4
                            height: cavaBar.height + 2
                            clip: true

                            Rectangle {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                height: spectrum.height + 2
                                radius: 0
                                gradient: mediaDock.cavaVerticalGradient
                                opacity: 0.50 + 0.30 * parent.parent.glowActivity
                            }
                        }

                        Item {
                            id: cavaBar
                            anchors.bottom: parent.bottom
                            width: parent.width
                            height: Math.max(2, Math.round(
                                (Number(mediaDock.levels[index] || 0) / 7) * 27
                            ))
                            clip: true

                            Rectangle {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                height: spectrum.height
                                radius: 0
                                gradient: mediaDock.cavaVerticalGradient
                            }

                            Behavior on height {
                                NumberAnimation {
                                    duration: 45
                                    easing.type: Easing.OutQuad
                                }
                            }
                        }
                    }
                }
            }
        }
}
