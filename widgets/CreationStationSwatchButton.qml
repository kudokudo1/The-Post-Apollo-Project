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
    // Only the Palette rail currently owns the requested alternate
    // selection recipe; other editor swatches keep their existing contract.
    property bool paletteSelection:false
    readonly property bool paletteReverse:swatchStyled&&paletteSelection
        &&Style.paletteReverseSelected(swatchInk,Colors.yellow,Colors.magenta)
    readonly property color paletteSelectedFace:paletteReverse?Colors.magenta:Colors.yellow
    readonly property color paletteSelectedRim:paletteReverse?Colors.yellow:Colors.magenta
    function readableFace(stateColor){return swatchStyled?Style.preserveFace(swatchInk,stateColor,idleFillColor):stateColor;}
    idleFillColor:swatchStyled?(Style.contrastNeeded(swatchInk)?"#C7D0D2":Colors.black):(mediaBackHardware?mediaBackCapFill:Colors.black)
    hoverFillColor:readableFace(Colors.yellow)
    pressedFillColor:readableFace(destructive?destructiveColor:Colors.magenta)
    selectedFillColor:swatchStyled&&paletteSelection?paletteSelectedFace:readableFace(redActionFace?Colors.black:Colors.yellow)
    keyboardSelectedFillColor:swatchStyled&&paletteSelection&&selected?paletteSelectedFace:swatchStyled?readableFace(Colors.yellow):(redActionFace?Colors.yellow:selectedFillColor)
    selectedBorderColor:swatchStyled&&paletteSelection?paletteSelectedRim:(redActionFace?Colors.red:Colors.magenta)
    keyboardSelectedBorderColor:swatchStyled&&paletteSelection&&selected?paletteSelectedRim:(redActionFace?Colors.red:Colors.orange)
    idleBorderColor:swatchStyled?swatchInk:accentColor
    idleForegroundColor:swatchStyled?swatchInk:(mediaBackHardware?mediaBackLegendInk:redActionFace?Colors.white:accentColor)
    hoverForegroundColor:swatchStyled?swatchInk:(Qt.colorEqual(accentColor,Colors.red)?Colors.red:Colors.orange)
    pressedForegroundColor:swatchStyled?swatchInk:Colors.black
    selectedForegroundColor:swatchStyled?swatchInk:(redActionFace?Colors.red:Colors.magenta)
    keyboardSelectedForegroundColor:hoverForegroundColor
}
