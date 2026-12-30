import QtQuick
import "../components"
import "CreationStationSwatchStyle.js" as Style

// One existing ActionButton border, never a second outline or an inset face.
// Idle rim matches the actual sample. Normal Post Apollo hover/selection
// border and glow semantics stay intact. State fill remains when readable;
// only an ink/face contrast collision retains the full idle backing.
ActionButton {
    id:swatch
    required property color swatchInk
    property bool swatchStyled:true
    function readableFace(stateColor){return swatchStyled?Style.preserveFace(swatchInk,stateColor,idleFillColor):stateColor;}
    idleFillColor:swatchStyled?(Style.contrastNeeded(swatchInk)?"#C7D0D2":Colors.black):(mediaBackHardware?mediaBackCapFill:Colors.black)
    hoverFillColor:readableFace(Colors.yellow)
    pressedFillColor:readableFace(destructive?destructiveColor:Colors.magenta)
    selectedFillColor:readableFace(redActionFace?Colors.black:Colors.yellow)
    keyboardSelectedFillColor:swatchStyled?readableFace(Colors.yellow):(redActionFace?Colors.yellow:selectedFillColor)
    idleBorderColor:swatchStyled?swatchInk:accentColor
    idleForegroundColor:swatchStyled?swatchInk:(mediaBackHardware?mediaBackLegendInk:redActionFace?Colors.white:accentColor)
    hoverForegroundColor:swatchStyled?swatchInk:(Qt.colorEqual(accentColor,Colors.red)?Colors.red:Colors.orange)
    pressedForegroundColor:swatchStyled?swatchInk:Colors.black
    selectedForegroundColor:swatchStyled?swatchInk:(redActionFace?Colors.red:Colors.magenta)
    keyboardSelectedForegroundColor:hoverForegroundColor
}
