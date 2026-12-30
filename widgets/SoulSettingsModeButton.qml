import QtQuick
import "../components"

// Settings-only regular one-pixel PA ModeButton treatment. The familiar
// active close/wide halos remain in ModeButton; add its shared geometry-only
// close glow behind the idle border so unselected controls remain legible.
ModeButton{
    id:button
    bordered:true
    borderThickness:1
    property bool idleBorderGlowEnabled:true
    HaloGlow{
        objectName:"soulSettingsIdleBorderHalo"
        parent:button;anchors.fill:parent;z:-1
        glowEnabled:button.idleBorderGlowEnabled&&button.bordered&&button.visible&&!button.selected&&!button.hovered&&!button.pressed
        spread:VisualLanguage.modeCloseSpread/3
        blur:2
        baseOpacity:VisualLanguage.modeCloseActiveOpacity
        glowStrength:.28
        color:button.idlePrimaryColor
    }
}
