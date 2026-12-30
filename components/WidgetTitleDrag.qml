import QtQuick
import "../widgets/WidgetTitleDragPolicy.js" as TitleDrag

// Explicitly mounted on an owner-admitted static title (or an equally safe
// dedicated grip), never on body text or ordinary controls. The actual
// layer-shell surface remains still until we submit one release intent.
MouseArea {
    id: grip
    objectName: "managedPositionDrag"
    property var snapshotReader: null
    property var submitter: null
    property var start: null
    property point pressPoint: Qt.point(0,0)
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    preventStealing: true
    cursorShape:pressed&&pressedButtons===Qt.LeftButton?Qt.ClosedHandCursor:Qt.OpenHandCursor
    onPressed: mouse=>{
        const sample=typeof snapshotReader==="function"?snapshotReader():null;
        start=TitleDrag.valid(sample)?sample:null;pressPoint=Qt.point(mouse.x,mouse.y);
        if(!start)mouse.accepted=false;
    }
    onCanceled:start=null
    onEnabledChanged:if(!enabled)start=null
    onReleased: mouse=>{
        const captured=start;start=null;
        if(!captured||typeof snapshotReader!=="function"||typeof submitter!=="function")return;
        const intent=TitleDrag.resolve(captured,snapshotReader(),mouse.x-pressPoint.x,mouse.y-pressPoint.y,
            mouse.button===Qt.LeftButton?"left":mouse.button===Qt.RightButton?"right":"");
        if(intent)submitter(intent.operation,intent.args);
    }
}
