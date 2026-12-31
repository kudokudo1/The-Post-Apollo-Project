import QtQuick

// Native multiline document editor; no input, wrapping, draft or selection
// behavior is replaced. The writing hand sits at Qt's own caret position.
TextEdit {
    id: textControl
    property bool useNativeCaret:false
    property string writingCaretObjectName:"apolloWritingCaret"
    cursorDelegate: useNativeCaret ? null : writingCursor
    Component {
        id:writingCursor
        Item {
            width:0;height:0
            Loader {
                active:textControl.visible&&textControl.enabled&&textControl.activeFocus&&!textControl.readOnly
                sourceComponent: AnimatedTextCursor {
                    objectName:textControl.writingCaretObjectName
                    input:textControl;multiline:true
                    nativeDelegatePlacement:true
                    glyphPixelSize:Math.max(9,Math.min(17,textControl.font.pixelSize+4,Math.round(textControl.cursorRectangle.height)))
                    visible:textControl.visible&&textControl.enabled&&textControl.activeFocus&&!textControl.readOnly
                }
            }
        }
    }
}
