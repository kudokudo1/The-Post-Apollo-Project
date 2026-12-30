import QtQuick
import "SoulShortcutPolicy.js" as Policy

// Owned by the existing session layout owner, not the Help Loader. Closing
// Help/Soul does not discard changes. No existing durable Soul settings
// store has been established, so these edits deliberately remain session-local.
QtObject {
    id:root
    property var overrides:({})
    readonly property var rows:Policy.rows(overrides)
    property string notice:""
    readonly property string settingsLifetime:"SESSION ONLY"
    function preview(id,key,modifiers){return Policy.preview(id,key,modifiers,overrides);}
    function rebind(id,key,modifiers,share=false){
        const c=Policy.normalizeChord(key,modifiers);key=c.key;modifiers=c.modifiers;
        const plan=preview(id,key,modifiers);
        if(!plan.ok){notice=plan.reason;return false;}
        if(plan.unchanged){notice="UNCHANGED";return true;}
        if(plan.share&&!share){notice="SHARED TOOL KEY // "+plan.peers.join(", ");return false;}
        const defaultRow=Policy.defaults().find(r=>r.id===id),next=Object.assign({},overrides);
        if(defaultRow.key===key&&defaultRow.modifiers===modifiers)delete next[id];
        else next[id]={key:key,modifiers:modifiers};
        overrides=next;notice=plan.share?"SHARED TOOL CYCLE // "+plan.chord:"SHORTCUT UPDATED";return true;
    }
    function resetRow(id){
        const row=Policy.defaults().find(r=>r.id===id);
        if(!row||row.locked){notice="FIXED RECOVERY KEY";return false;}
        if(!Object.prototype.hasOwnProperty.call(overrides,id)){notice="ALREADY ORIGINAL";return true;}
        // Reset is explicit. Restoring the shared default is permitted; a
        // conflicting command must be moved first or Reset All used.
        if(!rebind(id,row.key,row.modifiers,true))return false;
        notice="ORIGINAL SHORTCUT RESTORED";return true;
    }
    function resetAll(){overrides={};notice="ALL ORIGINAL SHORTCUTS RESTORED";return true;}
}
