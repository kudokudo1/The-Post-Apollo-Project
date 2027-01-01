pragma Singleton
import QtQuick
QtObject {
    property int requests:0
    property string storageState:"ready"
    readonly property string errorCode:""
    readonly property string actionError:"fixture refuses actions"
    readonly property var snapshot: ({intents:[],writable:false})
    signal actionCompleted(string action,string intentId)
    function requestAccess() { requests++; return false; }
    function withdrawRequest() { requests++; return false; }
    function reloadFromDisk() { requests++; return false; }
}
