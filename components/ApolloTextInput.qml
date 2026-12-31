import QtQuick

// Native TextInput API, validation, masking, accessibility and selection are
// unchanged. Only its actual insertion caret is replaced by the established
// writing hand. Native delegate coordinates avoid an extra layout sibling.
TextInput {
    id: textControl
    property bool useNativeCaret: false
    property bool externalWritingCaret: false
    property string writingCaretObjectName: "apolloWritingCaret"
    cursorDelegate: useNativeCaret ? null : externalWritingCaret ? hiddenCursor : writingCursor
    Component { id:hiddenCursor; Item { width: 0; height: 0; visible: false; opacity: 0 } }
    Component {
        id:writingCursor
        Item {
            width:0;height:0
            Loader {
                active:textControl.visible&&textControl.enabled&&textControl.activeFocus&&!textControl.readOnly
                sourceComponent: AnimatedTextCursor {
                    objectName:textControl.writingCaretObjectName
                    input:textControl
                    nativeDelegatePlacement:true
                    glyphPixelSize:Math.max(9,Math.min(17,textControl.font.pixelSize+4,Math.round(textControl.cursorRectangle.height)))
                    visible:textControl.visible&&textControl.enabled&&textControl.activeFocus&&!textControl.readOnly
                }
            }
        }
    }
}
