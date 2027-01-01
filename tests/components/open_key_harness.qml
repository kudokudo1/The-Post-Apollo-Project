import QtQuick
import QtQuick.Window
import "../../components" as C
import "../../widgets" as W
import "../../widgets/tasks" as T
Window {
    id:root
    width:620;height:550;visible:true;color:"#181020"
    property int actions:0
    property int openFile:0
    property int openTask:0
    Row {
        x:8;y:8;spacing:8
        Repeater {
            model:[16,20,24,32,48]
            C.OpenArtwork { required property int modelData;objectName:"diagonal_"+modelData;width:modelData;height:modelData }
        }
        Repeater {
            model:[16,20,24,32,48]
            C.OpenArtwork { required property int modelData;objectName:"horizontal_"+modelData;height:modelData;width:modelData*2.4833;horizontal:true }
        }
    }
    Row {
        x:8;y:70;spacing:10
        C.OpenButton { objectName:"compact";width:40;height:25;labelPixelSize:9;onLeftClicked:root.actions++ }
        C.OpenButton { objectName:"square";width:32;height:32;showLabel:false;onLeftClicked:root.actions++ }
        C.OpenButton { objectName:"wide";width:185;height:36;label:"OPEN REFERENCE";onLeftClicked:root.actions++ }
        C.OpenButton { objectName:"disabled";width:94;height:30;available:false;onLeftClicked:root.actions++ }
        C.ActionButton { objectName:"ordinary";width:80;height:30;label:"LOAD";onLeftClicked:root.actions++ }
        C.OpenButton { objectName:"folder";width:120;height:30;label:"OPEN FOLDER";onLeftClicked:root.actions++ }
    }
    Row {
        x:8;y:435;spacing:8
        Repeater { model:[16,20,24,32,48]
            C.OpenArtwork { required property int modelData;objectName:"right_"+modelData;width:modelData;height:modelData;rightFacing:true }
        }
    }
    C.OpenButton { objectName:"rightButton";x:210;y:435;width:48;height:32;label:"GO TO";rightFacing:true;onLeftClicked:root.actions++ }
    C.OpenActionContent { objectName:"rightContent";x:270;y:435;width:48;height:32;caption:"GO TO";rightFacing:true }
    C.OpenControlArtwork {objectName:"rightMarkerWitness";x:380;y:420;width:120;height:120;rightFacing:true}
    C.OpenControlArtwork {objectName:"markerWitness";x:10;y:120;width:120;height:120}
    W.SoulCanvasDocumentMenu {objectName:"canvasMenu";x:150;y:120;width:190;height:280;onOpenFileRequested:root.openFile++}
    T.TaskTodayPane {
        objectName:"today";x:360;y:120;width:248;height:280
        todoSnapshot:({state:"ready",writable:false,items:[{id:"synthetic",title:"Synthetic task",done:false,dueDate:"2020-01-01",priority:"none"}]})
        onOpenTaskRequested:taskId=>{if(taskId==="synthetic")root.openTask++}
    }
}
