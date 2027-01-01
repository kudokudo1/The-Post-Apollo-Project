import QtQuick
import QtQuick.Window
import "../../widgets" as W
Window {
    id:root;width:320;height:120;visible:true
    property int writes:0
    property string savedRef:""
    property string savedIdentity:""
    property string savedLabel:""
    QtObject {
        id:store
        property bool ready:true
        property string status:""
        function label(ref,identity){return "Original"}
        function save(ref,identity,label){
            root.writes++;root.savedRef=ref;root.savedIdentity=identity;root.savedLabel=label
            status="LABEL SAVED";return true
        }
    }
    W.MediaDeckTakeLabelEditor{
        objectName:"takeEditor";x:5;y:5;available:true
        ref:"synthetic-take";identity:"synthetic-identity";store:store
    }
}
