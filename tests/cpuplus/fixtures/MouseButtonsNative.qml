import QtQuick
import QtQuick.Window
import "../../../widgets/cpuplus"
Window{
    id:w;width:330;height:900;visible:true
    CpuPlusMouseButtonPane{id:pane;width:330;waylandInput:true}
    function setup(){
        // Explicit synthetic physical capability receipt; no physical device.
        pane.groups=[{key:"fixture",name:"Fixture Mouse",unique:true,endpoints:[
            {identifier:"3141:32774:Mouse",name:"Mouse",kind:"pointer",unique:true,codes:[275]},
            {identifier:"3141:32774:Keyboard",name:"Mouse Keyboard",kind:"keyboard",unique:true,codes:[2,3]}
        ]}];pane.queryState="ready";pane.storeState="empty";
        pane.selectGroup("fixture");pane.selectEndpoint("3141:32774:Mouse");
    }
    function keyboard(){pane.selectEndpoint("3141:32774:Keyboard");}
    function state(){return JSON.stringify({candidate:pane.candidate,rows:pane.rows,learning:pane.learning,review:pane.reviewCode,message:pane.message,storage:pane.storeState});}
}
