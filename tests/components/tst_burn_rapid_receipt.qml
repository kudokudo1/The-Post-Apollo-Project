import QtQuick
import QtTest
import "../../components"
Item {
    id: root
    width:200;height:160
    property int commits:0
    property string dispatchedKey:""
    property string token:""
    BurnButton {
        id:burn;receiptVisualLayer:receipts;x:50;y:70;width:36;height:36;burnTargetKey:"exact:layer:001"
        onBurnCommitRequested:(key,value)=>{root.commits++;root.dispatchedKey=key;root.token=value}
    }
    BurnReceiptLayer { id:receipts; anchors.fill:parent;z:100 }
    TestCase {
        name:"RapidBurnReceipt"
        when:windowShown
        function test_rapid_exact_targets() {
            mouseClick(burn,18,18,Qt.RightButton);compare(root.commits,1);verify(burn.burnWorking)
            burn.burnTargetKey="exact:layer:002"
            mouseClick(burn,18,18,Qt.RightButton);compare(root.commits,1)
            verify(!burn.finishBurn("exact:layer:002",root.token,true))
            verify(burn.finishBurn(root.dispatchedKey,root.token,true))
            compare(burn.burnState,"success")
            const presentation=receipts.capture(burn)
            verify(receipts.showReceipt(presentation))
            compare(receipts.activeCount,1)
            mouseClick(burn,18,18,Qt.RightButton)
            compare(root.commits,2);compare(root.dispatchedKey,"exact:layer:002");verify(burn.burnWorking)
            verify(findChild(burn,"burnReceiptGhost_1"),"fixed button retains its own fading prior result")
            const ghost=findChild(receipts,"burnReceiptGhost_1")
            verify(ghost);wait(100)
            verify(ghost.dispersal>0&&ghost.dispersal<1)
            verify(ghost.opacity<1);compare(ghost.scatterOrigin,Qt.point(18,18))
            verify(burn.finishBurn(root.dispatchedKey,root.token,true))
            mouseClick(burn,18,18,Qt.RightButton);compare(root.commits,2)
            burn.burnTargetKey="exact:layer:003"
            mouseClick(burn,18,18,Qt.LeftButton);verify(burn.burnArmedState);compare(root.commits,2)
            mouseClick(burn,18,18,Qt.LeftButton);compare(root.commits,2)
            wait(270);mouseClick(burn,18,18,Qt.LeftButton)
            compare(root.commits,3);compare(root.dispatchedKey,"exact:layer:003")
            tryCompare(receipts,"activeCount",0);verify(burn.successPresentationMs>=3500)
        }
    }
}
