import QtQuick
import QtQuick.Controls as Controls
import "../components"

// One contextual menu command grammar. Actual label and shortcut remain
// separate glyphs, with a symmetric inset and reactive sibling HASH hosts.
// Authors may reserve the right column for real editable controls (Hotkeys).
SoulSettingsModeButton {
    id: row
    textOnly:true
    customArtwork:true
    height:25
    labelFontSize:10
    property string hotkeyHint:""
    property string labelObjectName:"soulMenuCommandLabel"
    property string hintObjectName:"soulMenuCommandHint"
    property real contentInset:8
    property bool checkboxIndicator:false
    property real indicatorSize:16
    property color uncheckedColor:Colors.white
    property color checkedColor:Colors.magenta
    property real trailingReservation:0
    property bool selectableLabel:false
    property bool wrapLabel:false
    property bool alignLabelTop:false
    property color commandTitleColor:settingsArtwork?Colors.white:primaryColor
    readonly property real measuredLabelHeight:Math.max(25,labelFace.implicitHeight)
    readonly property alias labelFaceItem:labelFace
    readonly property alias hintFaceItem:hintFace
    primaryGlowEnabled:false
    labelGlowEnabled:false
    customPrimaryGlowSource:null
    customLabelGlowSource:null
    primaryGlowHost:labelFace.parent
    labelGlowHost:hintFace.parent
    labelGlowColor:Colors.orange
    Accessible.role:checkboxIndicator?Accessible.CheckBox:Accessible.Button
    Accessible.checkable:checkboxIndicator
    Accessible.checked:checkboxIndicator&&selected
    Accessible.name:labelText+(hotkeyHint?", "+hotkeyHint:"")
    Controls.ToolTip.visible:interactive&&hovered&&!pressed&&labelFace.truncated
    Controls.ToolTip.text:labelText+(hotkeyHint?" // "+hotkeyHint:"")
    activeFocusOnTab:interactive&&enabled
    keyboardActive:activeFocus
    keyboardSelected:activeFocus
    StarCheckIndicator {
        objectName:"soulMenuCheckIndicator"
        visible:row.checkboxIndicator
        x:row.contentInset
        anchors.verticalCenter:parent.verticalCenter
        width:row.indicatorSize;height:width
        checked:row.selected
        uncheckedColor:row.uncheckedColor
        checkedColor:row.checkedColor
        edgePadding:.6
    }
    Loader {
        active: row.settingsArtwork && !row.checkboxIndicator
        visible: active
        x: row.contentInset
        anchors.verticalCenter: parent.verticalCenter
        width: Math.max(1,Math.min(18,row.height-4));height:width
        sourceComponent: SettingsControlArtwork { activeInk: row.settingsInkActive; hoverInk: row.hovered }
    }
    Loader {
        active: row.resetArtwork && !row.settingsArtwork && !row.checkboxIndicator
        visible: active
        x:row.contentInset
        anchors.verticalCenter:parent.verticalCenter
        width:Math.max(1,Math.min(18,row.height-4));height:width
        sourceComponent:Item {
            ResetOuroborosArtwork {
                id:resetGlyph
                objectName:"resetOuroborosArtwork"
                activationTarget:row
                anchors.fill:parent
                ink:row.primaryColor
            }
            ArtworkHashGlow {
                anchors.fill:resetGlyph
                safeSource:resetGlyph
                requestedVisible:row.enabled && row.interactive && !row.pressed
                z:-1
            }
        }
    }
    SoulMenuHashText{
        id:labelFace
        objectName:row.labelObjectName
        x:row.contentInset+(row.checkboxIndicator?row.indicatorSize+4:(row.settingsArtwork||row.resetArtwork)?Math.max(1,Math.min(18,row.height-4))+4:0)
        width:Math.max(0,(row.trailingReservation>0?parent.width-row.trailingReservation-row.contentInset:hintFace.x-4)-x)
        height:row.wrapLabel?row.measuredLabelHeight:implicitHeight
        y:row.alignLabelTop?0:Math.max(0,(parent.height-height)/2)
        text:row.labelText
        font.pixelSize:row.labelFontSize
        color:row.commandTitleColor
        contextColor:row.commandTitleColor===Colors.black||row.commandTitleColor===Colors.white?row.primaryGlowColor:row.commandTitleColor===Colors.yellow?Colors.orange:row.commandTitleColor===Colors.green?Colors.omnitrix:row.commandTitleColor
        surfaceSelectable:row.selectableLabel
        surfaceRole:row.selectableLabel?"ordinary":"control"
        wrapMode:row.wrapLabel?Text.Wrap:Text.NoWrap
        elide:row.wrapLabel?Text.ElideNone:Text.ElideRight
        verticalAlignment:Text.AlignVCenter
    }
    SoulMenuHashText{
        id:hintFace
        objectName:row.hintObjectName
        anchors.right:parent.right
        anchors.rightMargin:row.contentInset
        anchors.verticalCenter:parent.verticalCenter
        text:row.hotkeyHint
        font.pixelSize:row.labelFontSize
        color:row.pressed?row.pressedPrimaryColor:row.selected?Colors.black:Colors.orange
        contextColor:Colors.orange
        surfaceSelectable:false
        visible:text.length>0
    }
}
