import QtQuick
// Paint actual ordered document layers. This is reused by the artboard and
// miniature; the owner supplies exact content and admitted local asset sources.
Item{
    id:root
    required property var board
    required property var layers
    required property real zoom
    property real offsetX:0
    property real offsetY:0
    property int sourceLimit:4096
    property string objectPrefix:"soulArtboard"
    clip:true
    Repeater{
        model:root.layers
        Item{
            id:layerHost
            required property var modelData
            objectName:root.objectPrefix+"Layer_"+modelData.id
            anchors.fill:parent
            visible:modelData.visible
            opacity:modelData.opacity/100
            Repeater{
                model:layerHost.modelData.content
                Image{
                    required property var modelData
                    objectName:root.objectPrefix+"Image_"+modelData.sha256
                    source:root.board?.assetSources?.[modelData.sha256]??""
                    asynchronous:true;cache:false;smooth:true
                    x:-root.offsetX;y:-root.offsetY
                    width:modelData.width*root.zoom;height:modelData.height*root.zoom
                    sourceSize.width:Math.min(root.sourceLimit,modelData.width);sourceSize.height:Math.min(root.sourceLimit,modelData.height)
                    fillMode:Image.Stretch;visible:status===Image.Ready
                }
            }
        }
    }
}
