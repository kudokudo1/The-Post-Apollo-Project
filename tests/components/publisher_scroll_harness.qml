import QtQuick
import QtQuick.Window
import qs.services.publisher
import "../../widgets/publisher"
Window {
    width:790; height:520; visible:true
    readonly property int ownerRequests: PublisherTemplateStore.requests + PublisherAccessIntentStore.requests
    PublisherAccessPane { x:25; y:25; width:350; height:300 }
    PublisherTemplatePane { x:410; y:25; width:350; height:300 }
}
