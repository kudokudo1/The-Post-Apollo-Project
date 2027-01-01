pragma Singleton
import QtQuick
QtObject {
    property int requests: 0
    readonly property var rows: Array.from({length:24}, (_,i)=>({id:"fixture-"+i,title:"Synthetic provider "+i,status:"HOLD",accent:"orange",detail:"Synthetic placeholder",context:"No account"}))
    readonly property var summary: ({publicSources:0,keyRequired:0,unverifiedAccounts:0})
    function entry(id) { return null; }
    function refreshSocial() { requests++; return "REFUSED IN FIXTURE"; }
}
