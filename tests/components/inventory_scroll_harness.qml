import QtQuick
import QtQuick.Window
import "../../widgets"
import "../../widgets/hub"
Window {
    id: root
    width: 620; height: 450; visible: true
    property int requests: 0
    QtObject {
        id: synthetic
        property bool saveCardStorageMounted: true
        property bool saveCardStorageViewOpen: true
        property var saveCardStorageRows: Array.from({length:30}, (_,i)=>({title:"Synthetic "+i,detail:"Empty detail",section:false}))
        function closeStorageView() { root.requests++ }
    }
    AngelSaveCardStorageView { x:30; y:30; width:250; height:180; owner:synthetic }
    ApolloHubGearDrawer { x:330; y:30; width:250; height:180; available:true; onGearRequested:root.requests++ }
}
