import QtQuick
import QtQuick.Window
import "../../../../components"
Window {
    id:window
    width:850;height:680;visible:true
    property alias host:host
    property alias record:record
    property bool baseline:false
    readonly property var apps:Array.from({length:1500},(_,i)=>({id:"org.fixture.App"+i,name:"Application "+i,genericName:i===713?"unique-phrase":""}))
    QtObject{id:record;objectName:"fixtureRecord";property int applies:0;property var applied:null;property double mountedAt:0}
    AppControlColdHost{id:host;objectName:"fixtureHost";sourceUrl:Qt.resolvedUrl("HeavyMount.qml");shellBindings:record}
    Loader {
        anchors.fill:parent
        active:host.showPlaceholder&&!window.baseline
        sourceComponent:AppControlEarlyPage{
            host:window.host;applications:window.apps;favoriteKeys:["org.fixture.App713","org.fixture.App999"]
        }
    }
    function open(){host.toggle()}
    function close(){host.close()}
    function findItem(item,name){if(item.objectName===name)return item;for(const c of item.children??[]){const v=findItem(c,name);if(v)return v;}return null;}
    function getItem(name){return findItem(contentItem,name)}
    function pointFor(item){return item.mapToItem(contentItem,item.width/2,item.height/2)}
}
