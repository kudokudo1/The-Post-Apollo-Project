import QtQuick
import QtTest
import "../../components" as C
import "../../widgets" as W
Item {
 id: root; width:620;height:850
 property int cancellations:0
 property int submits:0
 QtObject {
  id: owner;property bool canEnterPassword:true;property bool canUseSavedCredentials:false
  property bool needsPassword:true;property var pendingTarget:({})
  function securityLabel(t){return "SYNTHETIC"}
  function validPassword(v){return v.length>0}
  function cancelPassword(){root.cancellations++;return true}
  function submitPassword(v){root.submits++;return true}
 }
 W.NetworkWifiPasswordPane{id:network;x:10;y:10;width:280;height:implicitHeight;actionOwner:owner}
 W.FinanceTransactionDraftPane{id:finance;x:10;y:180;open:true;payeeText:"Synthetic Draft";amountText:"17.00"}
 function findCancel(item) {
  if(item.label==="CANCEL"&&Array.from(item.children||[]).some(c=>c.objectName==="cancelStopArtwork"))return item
  for(const child of item.children||[]){const found=findCancel(child);if(found)return found}
  return null
 }
 TestCase {
  name:"ActualCancelOwners";when:windowShown
  function test_network_abort_clears_only(){
   const input=findChild(network,"networkWifiPassword"),button=findChild(network,"networkWifiPasswordCancel")
   input.text="synthetic-only";verify(findChild(button,"cancelStopArtwork"))
   compare(button.activeBorderColor,C.Colors.red)
   mousePress(button,button.width/2,button.height/2,Qt.LeftButton)
   compare(root.cancellations,0);compare(input.text,"synthetic-only")
   mouseRelease(button,button.width/2,button.height/2,Qt.LeftButton)
   compare(root.cancellations,1);compare(root.submits,0);compare(input.text,"")
  }
  function test_transaction_cancel(){
   finance.open=true;finance.payeeText="Synthetic Draft";wait(50)
   const cancel=findChild(finance,"financeTransactionCancel");verify(cancel,"exact cancel");verify(findChild(cancel,"cancelStopArtwork"),"shared art");verify(finance.open,"draft open")
   mouseClick(cancel,cancel.width/2,cancel.height/2,Qt.LeftButton)
   tryCompare(finance,"open",false);compare(finance.payeeText,"")
  }
 }
}
