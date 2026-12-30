import QtQuick
import "../components"
import "CreationStationIconInventory.js" as Inventory
Item {
    id:art
    property var record:null
    property color ink:Colors.white
    readonly property var sourceRow:record?.kind==="catalog"?Inventory.rows.find(row=>row.id===record.id):null
    readonly property bool hasImage:record?.kind==="png"||!!sourceRow?.path
    readonly property bool ready:visible&&(hasImage?image.status===Image.Ready:glyph.text.length>0)
    visible:!!record
    Image {
        id:image;anchors.fill:parent;visible:art.visible&&art.hasImage
        source:!visible?"":art.record.kind==="png"?"data:image/png;base64,"+art.record.receipt.png:Qt.resolvedUrl("../assets/"+art.sourceRow.path)
        sourceSize:Qt.size(192,192);fillMode:Image.PreserveAspectFit;smooth:true;cache:false
    }
    Text {
        id:glyph;anchors.fill:parent;visible:art.visible&&!art.hasImage
        text:visible?art.sourceRow?.glyph??"":""
        textFormat:Text.PlainText;font.family:art.sourceRow?.font??""
        font.pixelSize:Math.max(8,Math.min(width,height)*.8);fontSizeMode:Text.Fit;minimumPixelSize:6
        color:art.ink;horizontalAlignment:Text.AlignHCenter;verticalAlignment:Text.AlignVCenter
    }
}
