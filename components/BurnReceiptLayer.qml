import QtQuick

// Render-only receipt witness for list delegates which disappear when their
// actual owner removes a record. No target, text, storage, or authority.
Item {
    id:root
    readonly property int activeCount:receipts.count
    property int serial:0
    clip:true
    function capture(button){
        if(!button||!button.visible||button.width<=0||button.height<=0)return null;
        const p=button.mapToItem(root,0,0);
        return {gx:p.x,gy:p.y,gw:button.width,gh:button.height,quiet:button.reducedMotion===true};
    }
    function showReceipt(presentation){
        if(!visible||!presentation)return false;
        if(receipts.count>=8)receipts.remove(0);
        receipts.append(Object.assign({receiptId:++serial},presentation));return true;
    }
    function retire(id){for(let i=0;i<receipts.count;i++)if(receipts.get(i).receiptId===id){receipts.remove(i);return;}}
    onVisibleChanged:if(!visible)receipts.clear()
    ListModel{id:receipts}
    Repeater{
        model:receipts
        delegate:Item{
            id:ghost
            required property int receiptId
            required property real gx
            required property real gy
            required property real gw
            required property real gh
            required property bool quiet
            objectName:"burnReceiptGhost_"+receiptId
            x:gx;y:gy;width:gw;height:gh
            Accessible.role:Accessible.StaticText
            Accessible.name:"Burn complete"
            Rectangle{anchors.fill:parent;color:Colors.black;border.color:Colors.red;border.width:1;radius:3;opacity:.25+.75*ash.fireState.embers}
            Item{
                anchors.centerIn:parent;width:Math.max(1,Math.min(parent.width,parent.height)-4);height:width
                opacity:quiet?1:ash.fireState.flame
                ArtworkHashGlow{anchors.fill:icon;z:-1;safeSource:icon;requestedVisible:icon.status===Image.Ready;stateOpacity:1}
                Image{id:icon;anchors.fill:parent;source:"../assets/icons/burn.svg";fillMode:Image.PreserveAspectFit;sourceSize:Qt.size(Math.ceil(width),Math.ceil(height))}
            }
            BurnAshFeedback{id:ash;anchors.fill:parent;phase:"success";reducedMotion:ghost.quiet;z:4}
            EnergyProgressFace{anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom;anchors.margins:1;height:Math.max(3,Math.min(5,parent.height/6));phase:"success";progressMode:"indeterminate";variant:"default";caption:"";visualPlaybackRate:ash.playbackRate;reducedMotion:ghost.quiet;energyColor:Colors.orange;chassisColor:Colors.red;z:5}
            // The stale visual may overlap the next row. Consume pointer input
            // on that exact rectangle so a second click cannot delete it.
            MouseArea{anchors.fill:parent;acceptedButtons:Qt.LeftButton|Qt.RightButton;preventStealing:true;z:6}
            Timer{interval:ash.presentationDurationMs;running:true;repeat:false;onTriggered:root.retire(ghost.receiptId)}
        }
    }
}
