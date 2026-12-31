import QtQuick
import QtTest
import "../../widgets"
Item {
    id:root;width:400;height:400
    QtObject {
        id:owner
        property bool busy:false
        property bool outcomeUnknown:false
        property string notice:""
        property int trashMissingCount:0
        property var trashedProfiles:[
            {id:"fixture-a",path:"/fixture/a",owner:":1.23",version:"1",type:"wifi",name:"A",active:false,trashCanBurn:true,trashCanRestore:true,trashState:"TRASHED"},
            {id:"fixture-b",path:"/fixture/b",owner:":1.23",version:"1",type:"wifi",name:"B",active:false,trashCanBurn:true,trashCanRestore:true,trashState:"TRASHED"}]
        property var calls:[]
        signal settled(bool ok,var result,string action)
        function burnTrashed(row){
            if(busy||outcomeUnknown||!trashedProfiles.some(r=>r.id===row.id))return false;
            busy=true;calls=calls.concat([row.id]);return true;
        }
        function acknowledge(id){
            trashedProfiles=trashedProfiles.filter(r=>r.id!==id);busy=false;
            settled(true,{id:id},"burn-trashed")
        }
    }
    NetworkProfileTrashPane {id:pane;anchors.fill:parent;owner:owner;profileType:"wifi"}
    TestCase{
        name:"NetworkRapidBurn"
        when:windowShown
        function test_owner_receipt_releases_next_target(){
            let first=findChild(pane,"networkTrashBurn_0")
            verify(first);mouseClick(first,15,14,Qt.RightButton)
            compare(owner.calls.length,1);verify(pane.pendingBurn)
            const second=findChild(pane,"networkTrashBurn_1")
            verify(second);mouseClick(second,15,14,Qt.RightButton);compare(owner.calls.length,1)
            owner.acknowledge("fixture-a");compare(pane.pendingBurn,null)
            const layer=findChild(pane,"networkProfileTrashBurnReceiptLayer")
            compare(layer.activeCount,1);compare(pane.displayedRows.length,1)
            tryVerify(()=>findChild(pane,"networkTrashBurn_0")?.burnTargetKey===pane.keyFor(owner.trashedProfiles[0]))
            first=findChild(pane,"networkTrashBurn_0")
            mouseClick(first,15,14,Qt.RightButton)
            compare(owner.calls,["fixture-a","fixture-b"]);verify(pane.pendingBurn)
            owner.acknowledge("fixture-b");compare(pane.pendingBurn,null);compare(pane.displayedRows.length,0)
        }
        function test_scroll_deleted_network_profile_receipt(){
            owner.calls=[];
            owner.trashedProfiles=Array.from({length:12},(_,i)=>({id:"scroll-"+i,path:"/fixture/"+i,owner:":1.23",version:"1",type:"wifi",name:"Scroll "+i,active:false,trashCanBurn:true,trashCanRestore:true,trashState:"TRASHED"}));
            const layer=findChild(pane,"networkProfileTrashBurnReceiptLayer")
            layer.clearReceipts()
            const list=findChild(pane,"networkTrashProfileList")
            tryVerify(()=>list.contentHeight>list.height&&list.itemAtIndex(2));wait(100)
            let burn=findChild(list.itemAtIndex(2),"networkTrashBurn_2")
            verify(burn);mouseClick(burn,15,14,Qt.RightButton)
            compare(owner.calls,["scroll-2"])
            owner.acknowledge("scroll-2")
            compare(layer.activeCount,1)
            const ghost=findChild(layer,"burnReceiptGhost_"+layer.serial)
            verify(ghost);compare(ghost.parent.anchorItem,list.contentItem)
            wait(100)
            const oldY=list.contentY,oldGhost=ghost.mapToItem(root,0,0).y
            mouseWheel(list,80,list.height-18,0,-120,Qt.NoButton,Qt.NoModifier,0)
            tryVerify(()=>list.contentY>oldY+1,1400)
            tryVerify(()=>Math.abs(ghost.mapToItem(root,0,0).y-(oldGhost-(list.contentY-oldY)))<1.5,500)
            list.cancelFlick();list.contentY=oldY+15;wait(50)
            const next=findChild(list.itemAtIndex(2),"networkTrashBurn_2")
            verify(next)
            const p=next.mapToItem(root,15,14),local=ghost.mapFromItem(root,p.x,p.y)
            mouseClick(next,15,14,Qt.RightButton)
            compare(owner.calls,["scroll-2","scroll-3"])
            compare(ghost.scatterOrigin,local)
            owner.acknowledge("scroll-3");compare(pane.pendingBurn,null)
            tryVerify(()=>layer.activeCount<=1,800)
        }
    }
}
