import QtQuick
import "../components"
import "SoulMenuInk.js" as Ink

// Settings-only regular one-pixel PA ModeButton treatment. The familiar
// active close/wide halos remain in ModeButton; add its shared geometry-only
// close glow behind the idle border so unselected controls remain legible.
ModeButton{
    id:button
    bordered:true
    borderThickness:1
    property bool shortcutOperator:false
    labelTextFormatter:label=>Ink.layout(label,label,String(primaryColor),String(primaryGlowColor),({white:String(Colors.white),cyan:String(Colors.cyan),yellow:String(Colors.yellow),orange:String(Colors.orange),green:String(Colors.green),omnitrix:String(Colors.omnitrix),red:String(Colors.red),blue:String(Colors.blue),magenta:String(Colors.magenta)}),false,[],false,false,false,button.shortcutOperator).face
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
