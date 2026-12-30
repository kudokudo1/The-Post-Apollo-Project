import QtQuick

// Small true-size read-only witness of the *same* actual interactive button.
// Captures only this local specimen on edits, never the screen or a live owner.
Item {
    id:reference
    property Item sourceItem:null
    property var appearanceRevision:null
    property var retainedGrab:null
    property int generation:0
    property bool capturing:false
    readonly property bool active:visible&&!!sourceItem&&sourceItem.width>0&&sourceItem.height>0
    readonly property bool ready:picture.status===Image.Ready&&!!retainedGrab
    function refresh(clear){
        generation++
        if(clear){picture.source="";retainedGrab=null}
        if(active&&!capturing)coalesce.restart()
    }
    onSourceItemChanged:refresh(true)
    onAppearanceRevisionChanged:refresh(false)
    onActiveChanged:refresh(!active)
    Connections {
        target:reference.sourceItem
        ignoreUnknownSignals:true
        function onWidthChanged(){reference.refresh(false)}
        function onHeightChanged(){reference.refresh(false)}
        function onPressedChanged(){reference.refresh(false)}
        function onHoveredChanged(){reference.refresh(false)}
    }
    Timer {
        id:coalesce
        interval:40
        onTriggered:{
            if(!reference.active||reference.capturing)return;
            const item=reference.sourceItem,ticket=reference.generation
            reference.capturing=true;
            const started=item.grabToImage(result=>{
                reference.capturing=false;
                if(!reference.active)return;
                if(item!==reference.sourceItem||ticket!==reference.generation){coalesce.restart();return;}
                reference.retainedGrab=result;picture.source=result.url;
            },Qt.size(Math.max(1,Math.min(144,Math.round(item.width))),Math.max(1,Math.min(144,Math.round(item.height)))));
            if(!started)reference.capturing=false;
        }
    }
    Image {
        id:picture
        objectName:"creationStationUniversalReferenceImage"
        anchors.centerIn:parent
        width:reference.sourceItem?.width??0;height:reference.sourceItem?.height??0
        fillMode:Image.PreserveAspectFit
        cache:false
    }
}
