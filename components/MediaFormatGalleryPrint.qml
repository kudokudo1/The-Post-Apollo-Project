import QtQuick
import "MediaFormatArtwork.js" as Formats

// Print attached to each carrier's actual painted face. The containing
// media delegate retains pointer and accessible identity ownership.
Item {
    id: root
    required property var printWindows
    required property string fileName
    required property double fileSizeBytes
    readonly property string printMetadata:{
        const ext=Formats.extension(fileName).toUpperCase(),size=Formats.fileSizeLabel(fileSizeBytes);
        return ext+(ext&&size?" / ":"")+size;
    }
    readonly property var v:printWindows.view
    function px(value){return value*width/v[2]}
    function py(value){return value*height/v[3]}
    Accessible.ignored:true
    Repeater {
        model:[{rect:root.printWindows.name,value:root.fileName,primary:true},
            {rect:root.printWindows.metadata,value:root.printMetadata,primary:false}]
        Item {
            required property var modelData
            objectName:modelData.primary?"mediaGalleryFilePrint":"mediaGalleryMetadataPrint"
            x:root.px(modelData.rect[0]-root.v[0])
            y:root.py(modelData.rect[1]-root.v[1])
            width:root.px(modelData.rect[2]);height:root.py(modelData.rect[3])
            rotation:root.printWindows.rotation||0
            readonly property string printedText:modelData.value
            clip:true
            Rectangle {
                anchors.fill:parent
                visible:!root.printWindows.bare
                radius:Math.min(1,height*.10)
                color:root.printWindows.paper
                opacity:.9
            }
            Text {
                objectName:modelData.primary?"mediaGalleryFilenameInk":"mediaGalleryMetadataInk"
                anchors.fill:parent;anchors.leftMargin:1;anchors.rightMargin:1
                text:modelData.value;textFormat:Text.PlainText
                color:root.printWindows.ink
                font.bold:modelData.primary
                font.pixelSize:Math.max(1,Math.min(15,Math.floor(height*.84)))
                elide:Text.ElideMiddle
                horizontalAlignment:Text.AlignHCenter;verticalAlignment:Text.AlignVCenter
                Accessible.ignored:true
            }
        }
    }
}
