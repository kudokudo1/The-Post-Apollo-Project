import QtQuick
import QtQuick.Window
import "../../widgets"
import "../../components"
Window {
 id: fixture
 width: 760; height: 850; visible:true; color: "#28334b"
 property int calls:0
 property string selected:""
 function destination(text){calls++;selected=text;return true;}
 Component.onCompleted: {
  SelectedTextDraftRouter.notesDestination=fixture.destination
  SelectedTextDraftRouter.cherryDestination=fixture.destination
 }
 Component.onDestruction: {
  SelectedTextDraftRouter.notesDestination=null
  SelectedTextDraftRouter.cherryDestination=null
 }
 function hitRange(item, from, to) {
   const a=item.positionToRectangle(from),b=item.positionToRectangle(to);
   return [item.mapToItem(contentItem,a.x,a.y+a.height/2),item.mapToItem(contentItem,b.x,b.y+b.height/2)];
 }
 function pointFor(item) {return item.mapToItem(contentItem,item.width/2,item.height/2)}
 function reveal(item, viewport) {
  const y=item.mapToItem(viewport.contentItem,0,0).y;
  viewport.contentY=Math.max(0,Math.min(viewport.contentHeight-viewport.height,y-35));
 }
 function menuPoint(menu,i){return pointFor(menu.itemAt(i))}
 PrismSoulReader {
   objectName:"actualSoul"; x:10;y:10;width:700;height:800
 }
}
