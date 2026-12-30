import QtQuick

// Session-local, explicitly owner-captured history. No persistence, timer,
// global key binding, or writer. Selection and source semantics are supplied
// by the owner; unrelated observations never become an edit.
QtObject {
    id:history
    property string scope:"draft"
    readonly property int limit:32
    required property var capture
    required property var restore
    property var fingerprint:value=>JSON.stringify(value)
    property var stacks:({})
    property var gesture:null
    readonly property var current:stacks[scope]??({undo:[],redo:[]})
    readonly property bool canUndo:gesture===null&&current.undo.length>0
    readonly property bool canRedo:gesture===null&&current.redo.length>0
    function copy(value){return value===null||value===undefined?null:JSON.parse(JSON.stringify(value));}
    function snap(){return copy(capture());}
    function same(a,b){return a!==null&&b!==null&&fingerprint(a)===fingerprint(b);}
    function setStack(key,value){stacks=Object.assign({},stacks,{[key]:value});}
    function commit(before,after,key){
        if(before===null||after===null||same(before,after))return false;
        const prior=stacks[key]??({undo:[],redo:[]});
        setStack(key,{undo:prior.undo.concat([{before:copy(before),after:copy(after)}]).slice(-Math.max(1,limit)),redo:[]});
        return true;
    }
    function record(before){return gesture===null&&commit(before,snap(),scope);}
    function begin(){
        if(gesture!==null)return false;
        const value=snap();if(value===null)return false;
        gesture={before:value,scope:scope};return true;
    }
    function end(){
        if(gesture===null)return false;
        const prior=gesture;gesture=null;
        return prior.scope===scope&&commit(prior.before,snap(),scope);
    }
    function clear(){
        gesture=null;const next=Object.assign({},stacks);delete next[scope];stacks=next;
    }
    function clearAll(){gesture=null;stacks=({});}
    function traverse(forward){
        if(forward?!canRedo:!canUndo)return false;
        const prior=current, from=forward?prior.redo:prior.undo;
        const action=from[from.length-1],expected=forward?action.before:action.after,target=forward?action.after:action.before;
        if(!same(snap(),expected)||restore(copy(target))!==true||!same(snap(),target))return false;
        setStack(scope,forward?{undo:prior.undo.concat([action]),redo:prior.redo.slice(0,-1)}
            :{undo:prior.undo.slice(0,-1),redo:prior.redo.concat([action])});
        return true;
    }
}
