import QtQuick
import "../components"

Column{
    id:root
    property var profile:null
    property var choices:[]
    property string currentParent:""
    property var compatibleTypes:[]
    property bool allowEmpty:true
    property bool admitted:true
    property string caption:"PARENT DEVICE"
    signal chosen(var patch)
    spacing:3
    readonly property var effectiveChoices:{
        const rows=allowEmpty?[{id:"",label:"None / automatic",kind:"",path:"",version:""}]:[];
        const eligible=(choices??[]).filter(r=>compatibleTypes.includes(r.nativeType)&&r.id!==profile?.id&&r.id!==profile?.link?.interfaceName);
        for(const r of eligible)if(eligible.filter(other=>other.id===r.id).length===1)rows.push(r);
        if(currentParent&&!rows.some(r=>r.id===currentParent))rows.push({id:currentParent,label:currentParent+" // saved, unavailable",kind:"",path:"",version:""});
        return rows;
    }
    NetworkHashText{width:parent.width;text:root.caption;color:Colors.cyan;font.pixelSize:10}
    SoulCanvasCombo{objectName:root.objectName+"Combo";width:parent.width;height:28;implicitWidth:width;model:root.effectiveChoices;textRole:"label";enabled:root.admitted;currentIndex:root.effectiveChoices.findIndex(r=>r.id===root.currentParent)
        onActivated:i=>{const r=root.effectiveChoices[i];if(!r||r.id&&!r.path)return;root.chosen({parent:r.id,parentPath:r.path,parentKind:r.kind,parentVersion:r.version??""})}}
}
