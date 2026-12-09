import QtQuick
import QtQuick.Effects

// Native geometry-only front perimeter. No sampling, polling or input.
Loader {
    id: perimeterGlow
    property bool requested: true
    property real lineThickness: 1
    property real perimeterRadius: 0
    property real blurReach: 4
    property color glowColor: "white"
    property real glowOpacity: 0.70
    active: requested && width > 0 && height > 0
        && lineThickness > 0 && blurReach > 0 && glowOpacity > 0
    visible: active
    sourceComponent: Item {
        id: frontGlow
        readonly property real lineWidth: Math.min(perimeterGlow.lineThickness,
            width / 2, height / 2)
        readonly property real reach: Math.max(0, Math.min(12,
            perimeterGlow.blurReach,
            (Math.min(width, height) - lineWidth - 2) / 2))

        readonly property real cornerRadius: Math.max(0, Math.min(
            perimeterGlow.perimeterRadius, width / 2, height / 2))
        readonly property real arcRadius: Math.max(0, cornerRadius - lineWidth / 2)

        Repeater {
            model: 4
            delegate: RectangularShadow {
                required property int index
                readonly property bool horizontal: index < 2
                x: horizontal ? frontGlow.cornerRadius
                    : (index === 2 ? 0 : frontGlow.width - width)
                y: horizontal ? (index === 0 ? 0 : frontGlow.height - height)
                    : Math.max(frontGlow.lineWidth, frontGlow.cornerRadius)
                width: horizontal ? Math.max(0, frontGlow.width - 2 * frontGlow.cornerRadius)
                    : frontGlow.lineWidth
                height: horizontal ? frontGlow.lineWidth
                    : Math.max(0, frontGlow.height - 2 * Math.max(frontGlow.lineWidth, frontGlow.cornerRadius))
                blur: frontGlow.reach
                spread: 0
                radius: 0
                color: perimeterGlow.glowColor
                opacity: perimeterGlow.glowOpacity
            }
        }

        // Three short chords per quarter-circle preserve the rounded
        // perimeter without returning to a sampled texture or face wash.
        // Square modules allocate no additional corner effects.
        Repeater {
            model: frontGlow.arcRadius > 0 ? 12 : 0
            delegate: RectangularShadow {
                required property int index
                readonly property int corner: Math.floor(index / 3)
                readonly property real angle: (corner * 90 + (index % 3 + 0.5) * 30) * Math.PI / 180
                readonly property real cx: corner === 0 || corner === 3
                    ? frontGlow.width - frontGlow.cornerRadius : frontGlow.cornerRadius
                readonly property real cy: corner < 2
                    ? frontGlow.height - frontGlow.cornerRadius : frontGlow.cornerRadius
                readonly property real chordRadius: frontGlow.arcRadius * Math.cos(Math.PI / 12)
                width: 2 * frontGlow.arcRadius * Math.sin(Math.PI / 12)
                height: frontGlow.lineWidth
                x: cx + chordRadius * Math.cos(angle) - width / 2
                y: cy + chordRadius * Math.sin(angle) - height / 2
                rotation: angle * 180 / Math.PI + 90
                blur: frontGlow.reach
                spread: 0
                radius: 0
                color: perimeterGlow.glowColor
                opacity: perimeterGlow.glowOpacity
            }
        }
    }
}
