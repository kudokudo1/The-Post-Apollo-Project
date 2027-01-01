import QtQuick
import QtTest
import "../../widgets" as W
Item{
    id:root;width:300;height:650
    property int saveAs:0
    QtObject{id:owner;property int cancel:0;property int confirmed:0;function cancelReseparation(){cancel++}function confirmReseparation(view){confirmed++}}
    W.SoulCmykReseparationDialog{id:dialog;anchors.fill:parent;exporter:owner;canvas:root;onSaveAsRequested:root.saveAs++}
    TestCase{
        name:"CmykReview";when:windowShown
        function test_review(){
            const save=findChild(dialog,"soulCmykReseparateSaveAs")
            mouseClick(save,save.width/2,save.height/2);compare(root.saveAs,1);compare(owner.confirmed,0);compare(owner.cancel,1)
            const cancel=findChild(dialog,"soulCmykReseparateCancel")
            cancel.forceActiveFocus();keyClick(Qt.Key_Return);compare(owner.cancel,2);compare(owner.confirmed,0)
            const confirm=findChild(dialog,"soulCmykReseparateConfirm")
            confirm.forceActiveFocus();keyClick(Qt.Key_Space);compare(owner.confirmed,1)
            mouseClick(confirm,confirm.width/2,confirm.height/2);compare(owner.confirmed,2)
        }
    }
}
