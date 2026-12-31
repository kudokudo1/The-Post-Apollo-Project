import QtQuick

// Render-only receipt witness for list delegates which disappear when their
// actual owner removes a record. No target, text, storage, or authority.
Item {
    id:root
    readonly property int activeCount:receipts.length
    property int serial:0
    property var receipts:[]
    clip:true

    function ancestorOf(candidate,item){
        for(let p=item;p;p=p.parent)if(p===candidate)return true;
        return false;
    }
    function viewportFor(content){
        const view=content?.parent;
        // Flickable and its ListView/GridView subclasses expose the actual
        // contentItem. Do not depend on a delegate, objectName or owner type.
        return view&&view.contentItem===content&&typeof view.contentX==="number"&&typeof view.contentY==="number"?view:null;
    }
    function externalScrollContent(button){
        for(let p=button.parent;p;p=p.parent){
            if(viewportFor(p)&&!ancestorOf(p,root))return p;
        }
        // A fixed button's local fading receipt is already a descendant of
        // its scrolling content, so its existing local behavior is enough.
        return null;
    }
    function capture(button){
        if(!button||!button.visible||button.width<=0||button.height<=0)return null;
        const anchor=externalScrollContent(button);
        const p=button.mapToItem(anchor??root,0,0);
        return {gx:p.x,gy:p.y,gw:button.width,gh:button.height,quiet:button.reducedMotion===true,
            anchored:!!anchor,anchorItem:anchor};
    }
    // mapToItem alone is not a reactive QML binding. Read each live
    // ancestor's geometry (not the retired delegate) and scroll offsets so
    // movement, nested scrolling and viewport resize update the mapping.
    function trackPath(item){
        let visible=true;
        for(let p=item;p;p=p.parent){
            const geometry=[p.x,p.y,p.width,p.height,p.scale,p.rotation];
            visible=visible&&p.visible;
            const viewport=viewportFor(p);
            if(viewport){const offsets=[viewport.contentX,viewport.contentY];}
        }
        return visible;
    }
    function mappedPoint(anchor,x,y){
        if(!anchor)return Qt.point(x,y);
        trackPath(anchor);trackPath(root);
        return anchor.mapToItem(root,x,y);
    }
    function viewportClip(anchor){
        if(!anchor)return Qt.rect(0,0,0,0);
        trackPath(anchor);trackPath(root);
        let left=-Infinity,top=-Infinity,right=Infinity,bottom=Infinity,found=false;
        for(let p=anchor;p;p=p.parent){
            const view=viewportFor(p);
            if(!view)continue;
            found=true;
            const points=[view.mapToItem(root,0,0),view.mapToItem(root,view.width,0),
                view.mapToItem(root,0,view.height),view.mapToItem(root,view.width,view.height)];
            left=Math.max(left,Math.min(...points.map(q=>q.x)));
            top=Math.max(top,Math.min(...points.map(q=>q.y)));
            right=Math.min(right,Math.max(...points.map(q=>q.x)));
            bottom=Math.min(bottom,Math.max(...points.map(q=>q.y)));
        }
        return found?Qt.rect(left,top,Math.max(0,right-left),Math.max(0,bottom-top)):Qt.rect(0,0,0,0);
    }
    function showReceipt(presentation){
        if(!visible||!presentation||(presentation.anchored&&!presentation.anchorItem))return false;
        if(receipts.length>=8)retire(receipts[0].receiptId);
        const object=receiptFactory.createObject(root,Object.assign({receiptId:++serial},presentation));
        if(!object)return false;
        receipts=receipts.concat([object]);return true;
    }
    function retire(id){
        const object=receipts.find(r=>r.receiptId===id);
        if(!object)return;
        receipts=receipts.filter(r=>r!==object);
        object.visible=false;
        object.destroy();
    }
    function clearReceipts(){for(const item of receipts.slice())retire(item.receiptId);}
    onVisibleChanged:if(!visible)clearReceipts()
    // Explicit delivery from a live underlying button. The receipt
    // visual has no hit target and cannot consume or replay the event.
    function dispelFrom(button,x,y){
        if(!button)return;
        const p=button.mapToItem(root,x,y);
        for(const item of receipts)item.dispelAt(p);
    }

    Component {
        id:receiptFactory
        Item {
            id:host
            required property int receiptId
            required property real gx
            required property real gy
            required property real gw
            required property real gh
            required property bool quiet
            required property bool anchored
            property Item anchorItem:null
            readonly property point mapped:root.mappedPoint(anchorItem,gx,gy)
            readonly property rect viewport:anchored?root.viewportClip(anchorItem):Qt.rect(0,0,root.width,root.height)
            x:viewport.x;y:viewport.y;width:viewport.width;height:viewport.height
            visible:!anchored||!!anchorItem&&root.trackPath(anchorItem)&&width>0&&height>0
            clip:anchored
            function dispelAt(p){
                if(!visible)return;
                if(anchored&&(p.x<x||p.y<y||p.x>x+width||p.y>y+height))return;
                ghost.dispelAt(p);
            }
            Item {
                id:ghost
                objectName:"burnReceiptGhost_"+host.receiptId
                property real dispersal:0
                property point scatterOrigin:Qt.point(width/2,height/2)
                x:host.mapped.x-host.x;y:host.mapped.y-host.y;width:host.gw;height:host.gh
                opacity:1-dispersal

                Accessible.role:Accessible.StaticText
                Accessible.name:"Burn complete"
                Rectangle{anchors.fill:parent;color:Colors.black;border.color:Colors.red;border.width:1;radius:3;visible:host.quiet||!ash.artworkReady;opacity:.25+.75*ash.fireState.embers}
                Item{
                    anchors.centerIn:parent;width:Math.max(1,Math.min(parent.width,parent.height)-4);height:width
                    visible:host.quiet||!ash.artworkReady
                    opacity:host.quiet?1:ash.fireState.flame
                    ArtworkHashGlow{anchors.fill:icon;z:-1;safeSource:icon;requestedVisible:ghost.visible&&icon.visible&&icon.status===Image.Ready;stateOpacity:1}
                    Image{id:icon;anchors.fill:parent;source:"../assets/icons/burn.svg";fillMode:Image.PreserveAspectFit;sourceSize:Qt.size(Math.ceil(width),Math.ceil(height))}
                }
                BurnAshFeedback{id:ash;anchors.fill:parent;phase:"success";reducedMotion:host.quiet;receiptBody:true;dispersal:ghost.dispersal;dispersalOrigin:ghost.scatterOrigin;z:4}
                function dispelAt(p){
                    const local=mapFromItem(root,p.x,p.y);
                    if(scatter.running||local.x<0||local.y<0||local.x>width||local.y>height)return;
                    scatterOrigin=local;retireTimer.stop();scatter.start();
                }
                NumberAnimation {
                    id:scatter;target:ghost;property:"dispersal";to:1
                    duration:host.quiet?100:340;easing.type:Easing.OutCubic
                    onFinished:root.retire(host.receiptId)
                }
                Timer{id:retireTimer;interval:ash.presentationDurationMs;running:true;repeat:false;onTriggered:root.retire(host.receiptId)}
            }
        }
    }
}
