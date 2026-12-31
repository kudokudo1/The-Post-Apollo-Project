import QtQuick
import "../components"

// The PA dropdown owns presets; the numeric portion accepts an explicit
// bounded typed value without swallowing the chevron or changing tools.
Item {
    id:control
    property int value:0
    signal valueRequested(int next)
    readonly property var presets:[0,5,10,20,30,40,50,60,70,80,90,100]
    function restore(){entry.text=String(value);}
    function commit(){
        if(!entry.acceptableInput){restore();return;}
        const next=Number(entry.text);if(Number.isInteger(next)&&next>=0&&next<=100&&next!==value)valueRequested(next);
        restore();
    }
    onValueChanged:if(!entry.activeFocus)restore()
    SoulCanvasCombo {
        id:combo;objectName:"soulSnapStabilizerPresets";anchors.fill:parent
        model:control.presets;currentIndex:control.presets.indexOf(control.value);minimumPopupWidth:65
        // The actual numeric TextInput is the only visible value; do not
        // render a second selected caption beneath its translucent chassis.
        contentItem:Item{}
        onActivated:index=>{control.valueRequested(control.presets[index]);control.restore();}
        Accessible.name:"Stabilizer presets"
    }
    Rectangle {
        anchors.left:parent.left;anchors.leftMargin:1;anchors.top:parent.top;anchors.topMargin:1;anchors.bottom:parent.bottom;anchors.bottomMargin:1
        width:Math.max(0,parent.width-combo.actualIndicatorWidth-4);z:2;color:Colors.dark
        ApolloTextInput {
            id:entry;objectName:"soulSnapStabilizerValue";anchors.fill:parent;anchors.margins:1
            text:String(control.value);font.family:"GohuFont 11 Nerd Font Mono";font.pixelSize:10;color:Colors.white
            horizontalAlignment:TextInput.AlignHCenter;verticalAlignment:TextInput.AlignVCenter;selectByMouse:true
            inputMethodHints:Qt.ImhDigitsOnly;validator:IntValidator{bottom:0;top:100}
            Accessible.name:"Stabilizer strength 0 to 100"
            onAccepted:control.commit()
            onActiveFocusChanged:if(!activeFocus)control.restore()
            Keys.onEscapePressed:event=>{control.restore();entry.select(0,0);event.accepted=true;}
        }
    }
}
