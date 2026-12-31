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
    }
}
