import QtQuick
import QtQuick.Window
import "../../components"
Window {
 id: root
 visible: true; width: 600; height: 400; color: "#28334b"
 property string value: "Alpha beta gamma delta epsilon zeta eta theta iota kappa lambda"
 property int sampleWidth: 200
 property int calls: 0
 property string selected: ""
 function handoff(dest,text) { calls++; selected=text; return true }
 function hitRange(item, from, to) {
  const a=item.positionToRectangle(from), b=item.positionToRectangle(to)
  return [item.mapToItem(contentItem,a.x,a.y+a.height/2),item.mapToItem(contentItem,b.x,b.y+b.height/2)]
 }
 function menuPoint(menu,i) {const item=menu.itemAt(i); return item.mapToItem(contentItem,item.width/2,item.height/2)}
 SelectableGohuText {
  objectName:"sample"; x:10; y:10; width:root.sampleWidth
  font.pixelSize:13; wrapMode:Text.Wrap; lineHeight:1.25
  color:"white"; text:root.value
  selectedTextDraftHandoff: root.handoff
 }
 GohuText {
  objectName:"baseline"; x:240; y:10; width:root.sampleWidth
  font.pixelSize:13; wrapMode:Text.Wrap; lineHeight:1.25
  color:"white"; text:root.value
 }
 function churn() {
  for(let i=0;i<5;i++) {
   temporaryProbe.active=true;
   temporaryProbe.item.width=155+i;
   temporaryProbe.active=false;
  }
  temporaryProbe.active=true;
 }
 function closeChurn() { temporaryProbe.active=false }
 Loader {
  id: temporaryProbe
  x:10; y:160; width:200; height:80; active:false
  sourceComponent: SelectableGohuText {
   objectName:"transientSpaced"
   width:200; font.pixelSize:13; wrapMode:Text.Wrap; lineHeight:1.25
   text:"Alpha beta gamma delta epsilon zeta eta theta iota kappa lambda"
   color:"white"
  }
 }
}
