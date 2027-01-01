import QtQuick
import QtQuick.Controls as Controls
import "../components"

ModeButton{
    id:root
    required property var board
    required property var record
    required property var owner
    readonly property real bw:board?.width??board?.size??0
    readonly property real bh:board?.height??board?.size??0
    readonly property real fit:bw>0&&bh>0?Math.min(Math.max(0,width-2)/bw,Math.max(0,height-2)/bh):0
    textOnly:true;customArtwork:true;labelText:"";bordered:true
    selected:owner?.maskEditing&&owner.maskEditLayerId===record?.id
    Accessible.name:"Mask for "+record?.name
    Accessible.description:"Click to edit; Shift-click to enable or disable; Alt-click to toggle masked area overlay."
    Controls.ToolTip.visible:hovered
    Controls.ToolTip.delay:500;Controls.ToolTip.text:Accessible.description
    onTriggered:{
        if(activationModifiers&Qt.ShiftModifier)owner.setLayerMaskEnabled(record.id,!record.mask.enabled);
        else if(activationModifiers&Qt.AltModifier)owner.toggleMaskOverlay(record.id);
        else owner.chooseMaskThumbnail(record.id);
    }
    Item{
        anchors.centerIn:parent;width:root.bw*root.fit;height:root.bh*root.fit;clip:true
        SoulArtworkPaintCanvas{anchors.fill:parent;maskMode:true;maskBasis:root.record?.mask??null;marks:maskBasis?.content??[];scale:root.fit}
    }
    Rectangle{anchors.fill:parent;color:"transparent";border.width:1;border.color:root.selected?Colors.magenta:root.record?.mask?.enabled?Colors.rose:Colors.red}
    GohuText{anchors.centerIn:parent;visible:!root.record?.mask?.enabled;text:"×";color:Colors.red;font.pixelSize:Math.max(7,Math.min(root.width,root.height)*.6)}
}
