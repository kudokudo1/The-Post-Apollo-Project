pragma Singleton
import QtQuick
QtObject {
    property int requests:0
    property string storageState:"ready"
    readonly property string errorCode:""
    readonly property string actionError:"fixture refuses actions"
    readonly property var snapshot: ({state:"ready",writable:false,templates:Array.from({length:24},(_,i)=>({id:"fixture-"+i,category:"creator",name:"Synthetic "+i,pattern:"",facts:"",language:"en"}))})
    signal savedSuccessfully(string templateId)
    function saveTemplate() { requests++; return false; }
    function reloadFromDisk() { requests++; return false; }
}
