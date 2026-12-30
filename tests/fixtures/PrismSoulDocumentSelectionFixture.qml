import QtQuick
import QtQuick.Window
import "../../widgets"
import "../../components"
Window {
 id: fixture
 width: 760; height: 900; visible:true; color: "#28334b"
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
 property string topMode: "soul"
 property bool allowSelection: true
 DocumentSelectionScope {
    id: scope; anchors.fill: parent
    sessionEnabled: fixture.allowSelection && fixture.topMode==="soul"
    selectedTextDraftHandoff: function(destination,text) {return SelectedTextDraftRouter.request(destination,text)}
 }
 Row {
   x:10;y:5;spacing:6
   Repeater {
     model:["OVERVIEW","HOLOGRAM","LIGHT","PRISM","SOUL"]
     delegate: ModeButton {
       id: outerMode
       required property string modelData
       required property int index
       width:135;height:36;textOnly:true;labelText:modelData
       selected:fixture.topMode===modelData.toLowerCase()
       onTriggered:fixture.topMode=modelData.toLowerCase()
       DocumentSelectionFragment {
         parent:outerMode
         owner:scope;source:outerMode.documentLabelItem;value:outerMode.labelText;sequence:outerMode.index
       }
     }
   }
 }
 Row {
   x:10;y:47;spacing:6
   Repeater {
     model:["CREATOR SOUL","USER SOUL"]
     delegate:ModeButton {
       id:subMode
       required property string modelData
       required property int index
       width:347;height:28;textOnly:true;labelText:modelData
       DocumentSelectionFragment {
         parent:subMode
         owner:scope;source:subMode.documentLabelItem;value:subMode.labelText;sequence:10+subMode.index
       }
       onTriggered:if(index===1)fixture.topMode="user"
     }
   }
 }
 PrismSoulReader {
   documentSelectionOwner:scope
   objectName:"actualSoul"; x:10;y:82;width:700;height:800;visible:fixture.topMode==="soul"
 }
}
