import QtQuick
import QtTest
import "../../components"

Item {
    id:root
    width:240;height:230
    property int commits:0
    property string lastKey:""
    Rectangle{anchors.fill:parent;color:"#173459"}
    ListModel{id:rows;Component.onCompleted:{for(let i=0;i<10;i++)append({key:"row:"+i});}}
    ListView {
        id:list
        x:26;y:44;width:180;height:133
        clip:true;model:rows
        boundsBehavior:Flickable.StopAtBounds
        delegate:Item{
            required property string key
            required property int index
            width:list.width;height:40
            BurnButton{
                id:burn
                objectName:"scrollBurn_"+parent.index
                x:115;y:3;width:34;height:34
                receiptVisualLayer:receiptOverlay
                burnTargetKey:parent.key
                onBurnCommitRequested:(key,token)=>{
                    root.commits++;root.lastKey=key;
                    const p=receiptOverlay.capture(burn);
                    if(finishBurn(key,token,true)&&receiptOverlay.showReceipt(p))rows.remove(parent.index);
                }
            }
        }
    }
    Loader {
        id:nestedLoader;active:false
        sourceComponent:Flickable {
            x:20;y:30;width:160;height:110;contentWidth:160;contentHeight:260;clip:true
            property alias inner:inner
            property alias button:sample
            Flickable {
                id:inner
                x:10;y:45;width:125;height:105;contentWidth:250;contentHeight:180;clip:true
                BurnButton{id:sample;x:60;y:30;width:28;height:28}
            }
        }
    }
    BurnReceiptLayer{id:receiptOverlay;anchors.fill:parent;z:100}
    TestCase{
        name:"ScrollBurnReceipt"
        when:windowShown
        function near(a,b){verify(Math.abs(a-b)<1.5,JSON.stringify([a,b]));}
        function test_nested_scroll_clip_and_retired_view(){
            nestedLoader.active=true;wait(30)
            const outer=nestedLoader.item,inner=outer.inner
            const presentation=receiptOverlay.capture(outer.button)
            verify(presentation.anchored);compare(presentation.anchorItem,inner.contentItem)
            verify(receiptOverlay.showReceipt(presentation))
            const g=findChild(receiptOverlay,"burnReceiptGhost_"+receiptOverlay.serial)
            verify(g);const before=g.mapToItem(root,0,0)
            inner.contentX=12;inner.contentY=20;outer.contentY=15;wait(40)
            near(g.mapToItem(root,0,0).x,before.x-12)
            near(g.mapToItem(root,0,0).y,before.y-35)
            near(g.parent.y,60);near(g.parent.height,80)
            nestedLoader.active=false;wait(30)
            verify(!g.parent.visible||g.parent.anchorItem===null)
            receiptOverlay.clearReceipts();compare(receiptOverlay.activeCount,0)
        }
        function test_scroll_delete_clip_and_clickthrough(){
            list.contentY=10;wait(40);const initialOffset=list.contentY
            const b=list.itemAtIndex(1).children[0]
            const before=b.mapToItem(root,0,0)
            mouseClick(b,17,17,Qt.RightButton)
            compare(root.commits,1);compare(root.lastKey,"row:1");compare(rows.count,9);compare(receiptOverlay.activeCount,1)
            const ghost=findChild(receiptOverlay,"burnReceiptGhost_"+receiptOverlay.serial)
            verify(ghost);verify(ghost.parent.anchored)
            compare(ghost.parent.anchorItem,list.contentItem)
            near(ghost.mapToItem(root,0,0).y,before.y)
            compare(ghost.parent.clip,true)
            near(ghost.parent.y,list.y);near(ghost.parent.height,list.height)
            // Actual wheel on the live scrolling area, while erosion active.
            wait(100);verify(list.contentHeight>list.height);
            const oldY=list.contentY;const oldGhost=ghost.mapToItem(root,0,0).y
            mouseWheel(list,60,100,0,-120,Qt.NoButton,Qt.NoModifier,0)
            tryVerify(()=>list.contentY>oldY+1,1400,JSON.stringify([list.contentY,oldY,list.contentHeight,list.height]))
            tryVerify(()=>Math.abs(ghost.mapToItem(root,0,0).y-(oldGhost-(list.contentY-oldY)))<1.5,500)
            list.cancelFlick()
            list.contentY=100;wait(40)
            near(ghost.mapToItem(root,0,0).y,before.y-(100-initialOffset))
            // Even when the historic location is above the viewport, its
            // upward ember canvas cannot paint into the fixed header.
            const image=grabImage(root);const expected=Qt.rgba(23/255,52/255,89/255,1)
            for(let y=5;y<list.y-1;y+=3)for(let x=28;x<206;x+=4)compare(image.pixel(x,y),expected)
            list.contentY=20;wait(40)
            near(ghost.mapToItem(root,0,0).y,before.y-(20-initialOffset))
            const next=list.itemAtIndex(1).children[0]
            compare(next.burnTargetKey,"row:2")
            const point=next.mapToItem(root,17,17)
            const local=ghost.mapFromItem(root,point.x,point.y)
            mouseClick(next,17,17,Qt.RightButton)
            compare(root.commits,2);compare(root.lastKey,"row:2");compare(rows.count,8)
            verify(ghost.dispersal>0||ghost.scatterOrigin===local)
            near(ghost.scatterOrigin.x,local.x);near(ghost.scatterOrigin.y,local.y)
            tryVerify(()=>ghost.dispersal>0,200)
            tryVerify(()=>receiptOverlay.activeCount===1,800)
        }
    }
}
