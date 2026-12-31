import QtQuick
import Qt5Compat.GraphicalEffects

// Original AppControl insertion cursor. Mount as sibling of a TextInput or
// TextEdit, outside the input's glow layer. Input must suppress the native cursor.
Item {
    id: cursor
    property string documentSelectionRole:"exclude"
    required property Item input
    // Explicit opt-in preserves the original single-line placement.
    property bool multiline: false
    // Small native fields may fit the exact same glyphs to their line.
    property int glyphPixelSize: 17
    // Qt already places a native cursor delegate at its exact insertion
    // rectangle. Fit the decorative hand inside clipped/right-aligned tiny
    // fields rather than losing every glyph beyond the right edge.
    property bool nativeDelegatePlacement: false
    // The decorative cursor should not reserve horizontal
    // space in the input. These properties only drive the
    // idle star blink.
    property bool typingRecently: false
    property bool cursorStarsVisible: true
    property int trailingStarPhase: 0

    Timer {
        id: typingPauseTimer

        interval: 500
        repeat: false

        onTriggered: {
            cursor.typingRecently = false;
            cursor.cursorStarsVisible = true;
        }
    }

    Timer {
        id: cursorStarsBlinkTimer

        interval: 420
        repeat: true
        running: cursor.input.activeFocus
                 && !cursor.typingRecently

        onTriggered: {
            cursor.cursorStarsVisible =
                !cursor.cursorStarsVisible;
        }
    }

    Timer {
        id: trailingStarWaveTimer

        interval: 360
        repeat: true
        running: cursor.input.activeFocus
                 && !cursor.typingRecently

        onTriggered: {
            cursor.trailingStarPhase =
                (cursor.trailingStarPhase + 1) % 5;
        }
    }


    Connections {
        target: cursor.input
        function onTextChanged() {
            cursor.typingRecently = true;
            cursor.cursorStarsVisible = true;
            cursor.trailingStarPhase = 0;
            typingPauseTimer.restart();
        }
    }
    visible: cursor.input.activeFocus

    // Match the real insertion point instead of trailing behind
    // it. The native bar itself is suppressed above.
    transformOrigin: Item.TopLeft
    scale: nativeDelegatePlacement ? Math.min(1,Math.max(0,cursor.input.width)/Math.max(1,width)) : 1
    x: nativeDelegatePlacement
        ? Math.max(-cursor.input.cursorRectangle.x,Math.min(-1,cursor.input.width-cursor.input.cursorRectangle.x-width*scale))
        : cursor.input.x + cursor.input.cursorRectangle.x - 1
    y: nativeDelegatePlacement ? (cursor.input.cursorRectangle.height-height*scale)/2
        : cursor.input.y + (cursor.multiline ? cursor.input.cursorRectangle.y : 3)

    width: typingCursorVisual.implicitWidth
    height: nativeDelegatePlacement ? cursor.input.cursorRectangle.height
        : (cursor.multiline ? cursor.input.cursorRectangle.height : cursor.input.height)

    z: 50

    Row {
        id: typingCursorVisual

        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter

        spacing: -2

        GohuText {
            id: typingCursorStars

            text: "݁˖"

            font.pixelSize: cursor.glyphPixelSize
            color: Colors.orange

            opacity: cursor.typingRecently
                     || cursor.cursorStarsVisible
                     ? 1.0
                     : 0.02
        }

        Item {
            id: typingCursorHandGroup

            width: typingCursorHand.implicitWidth
            height: typingCursorHand.implicitHeight

            GohuText {
                id: typingCursorHand

                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter

                text: "✍︎"

                font.pixelSize: cursor.glyphPixelSize
                color: Colors.orange
            }

            // First decorative mark immediately behind the hand.
            // Including the hand in the shaping string prevents
            // the mark from becoming a detached/doubled glyph.
            GohuText {
                id: typingCursorNearStarOne

                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter

                text: "✍︎๋"

                font.pixelSize: cursor.glyphPixelSize
                color: Colors.orange

                opacity: cursor.typingRecently
                         ? 0.60
                         : cursor.trailingStarPhase === 0
                         ? 0.68
                         : cursor.trailingStarPhase === 1
                         ? 0.36
                         : cursor.trailingStarPhase === 4
                         ? 0.22
                         : 0.04
            }

            // Second decorative mark follows the first with an
            // overlapping phase instead of blinking one-by-one.
            GohuText {
                id: typingCursorNearStarTwo

                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter

                text: "✍︎࣭"

                font.pixelSize: cursor.glyphPixelSize
                color: Colors.orange

                opacity: cursor.typingRecently
                         ? 0.60
                         : cursor.trailingStarPhase === 0
                         ? 0.28
                         : cursor.trailingStarPhase === 1
                         ? 0.68
                         : cursor.trailingStarPhase === 2
                         ? 0.38
                         : 0.04
            }
        }

        GohuText {
            id: typingCursorTrailStar

            text: "⭑"

            font.pixelSize: cursor.glyphPixelSize
            color: Colors.orange

            opacity: cursor.typingRecently
                     ? 1.0
                     : cursor.trailingStarPhase === 0
                     ? 0.14
                     : cursor.trailingStarPhase === 1
                     ? 0.48
                     : cursor.trailingStarPhase === 2
                     ? 1.0
                     : cursor.trailingStarPhase === 3
                     ? 0.74
                     : 0.30
        }

        GohuText {
            id: typingCursorTrailPlus

            text: "₊ "

            font.pixelSize: cursor.glyphPixelSize
            color: Colors.orange

            opacity: cursor.typingRecently
                     ? 1.0
                     : cursor.trailingStarPhase === 0
                     ? 0.06
                     : cursor.trailingStarPhase === 1
                     ? 0.18
                     : cursor.trailingStarPhase === 2
                     ? 0.46
                     : cursor.trailingStarPhase === 3
                     ? 1.0
                     : 0.62
        }
    }

    DropShadow {
        anchors.fill: typingCursorVisual
        source: typingCursorVisual

        horizontalOffset: 0
        verticalOffset: 0

        radius: 5
        samples: 5

        opacity: 0.42
        color: Colors.orange

        transparentBorder: true
    }

}
